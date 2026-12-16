import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Downloads the current nidef.et catalog and regenerates the pinned font data
/// and the `NidefFonts` methods.
///
/// Run from anywhere inside the package:
///
/// ```sh
/// dart run tool/update_catalog.dart
/// ```
Future<void> main() async {
  final root = _packageRoot(Directory.current);
  final client = http.Client();
  try {
    final catalog =
        await _getJson(client, Uri.parse('https://nidef.et/api/v1/catalog'));
    if (catalog['schemaVersion'] != 1) {
      throw StateError(
          'Unsupported catalog schemaVersion: ${catalog['schemaVersion']}');
    }
    final releaseId = catalog['releaseId'] as String;
    final generation = catalog['generation'] as int;
    final manifestRef = catalog['manifest'] as Map<String, dynamic>;
    final manifestBytes = await _getVerifiedBytes(client, manifestRef);
    final manifest =
        jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
    final fontsRef = manifest['fonts'] as Map<String, dynamic>;
    final fontsBytes = await _getVerifiedBytes(client, fontsRef);
    final fontsJson = jsonDecode(utf8.decode(fontsBytes)) as List<dynamic>;

    final parsed = <_Family>[];
    for (final entry in fontsJson) {
      parsed.add(_Family.parse(entry as Map<String, dynamic>));
    }
    parsed.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _checkMethodNames(parsed);

    final licenseUrls =
        parsed.map((_Family family) => family.license.url).toSet();
    final licenseBodies = await _downloadLicenses(client, licenseUrls);
    for (final family in parsed) {
      final body = licenseBodies[family.license.url];
      if (body == null) {
        throw StateError('Missing license body for ${family.name}');
      }
      family.license.text = body.text;
      family.license.redistributionConfirmed =
          _redistributionConfirmed(body.text, family.license.identifier);
      if (sha256.convert(utf8.encode(body.text)).toString() !=
              family.license.sha256 ||
          utf8.encode(body.text).length != family.license.bytes) {
        throw StateError(
            'License text for ${family.name} did not round-trip to the catalog hash.');
      }
    }

    final generated = Directory(
        '${root.path}${Platform.pathSeparator}lib${Platform.pathSeparator}src${Platform.pathSeparator}generated');
    generated.createSync(recursive: true);
    final fontsSha = sha256.convert(fontsBytes).toString();
    File('${generated.path}${Platform.pathSeparator}nidef_font_catalog.g.dart')
        .writeAsStringSync(
      _catalogSource(
        releaseId: releaseId,
        generation: generation,
        fontsSha256: fontsSha,
        families: parsed,
      ),
    );
    File('${generated.path}${Platform.pathSeparator}nidef_fonts.g.dart')
        .writeAsStringSync(_apiSource(parsed));

    final confirmed = parsed
        .where((_Family family) => family.license.redistributionConfirmed)
        .length;
    stdout.writeln(
      'Pinned ${parsed.length} families from release $releaseId '
      '(generation $generation, $confirmed with confirmed redistribution).',
    );
  } finally {
    client.close();
  }
}

Directory _packageRoot(Directory start) {
  var dir = start;
  while (true) {
    final pubspec = File('${dir.path}${Platform.pathSeparator}pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('name: nidef_fonts')) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError(
          'Could not find the nidef_fonts package from ${start.path}.');
    }
    dir = parent;
  }
}

Future<Map<String, dynamic>> _getJson(http.Client client, Uri uri) async {
  final bytes = await _getBytes(client, uri);
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is! Map) {
    throw StateError('Expected a JSON object from $uri');
  }
  return Map<String, dynamic>.from(decoded);
}

Future<List<int>> _getVerifiedBytes(
    http.Client client, Map<String, dynamic> ref) async {
  final url = ref['url'] as String;
  final expectedSha = (ref['sha256'] as String).toLowerCase();
  final expectedBytes = ref['bytes'] as int;
  _requireNidefUrl(url);
  final bytes = await _getBytes(client, Uri.parse(url));
  final actualSha = sha256.convert(bytes).toString();
  if (bytes.length != expectedBytes || actualSha != expectedSha) {
    throw StateError('Catalog file $url failed SHA-256 or length check.');
  }
  return bytes;
}

Future<List<int>> _getBytes(http.Client client, Uri uri) async {
  final response = await client.get(uri).timeout(const Duration(minutes: 2));
  final resolved = response.request?.url;
  if (resolved != null && resolved.host != 'nidef.et') {
    throw StateError('Refusing redirect from $uri to $resolved');
  }
  if (response.statusCode != 200) {
    throw StateError('GET $uri failed with HTTP ${response.statusCode}.');
  }
  return response.bodyBytes;
}

Future<Map<String, _LicenseBody>> _downloadLicenses(
    http.Client client, Set<String> urls) async {
  final results = <String, _LicenseBody>{};
  final pending = urls.toList();
  var next = 0;

  Future<void> worker() async {
    while (true) {
      final index = next;
      if (index >= pending.length) {
        return;
      }
      next = index + 1;
      final url = pending[index];
      _requireNidefUrl(url);
      final bytes = await _getBytes(client, Uri.parse(url));
      results[url] = _LicenseBody(
          utf8.decode(bytes), bytes.length, sha256.convert(bytes).toString());
    }
  }

  await Future.wait(List<Future<void>>.generate(8, (_) => worker()));
  return results;
}

void _requireNidefUrl(String url) {
  final uri = Uri.parse(url);
  if (uri.scheme != 'https' || uri.host != 'nidef.et') {
    throw StateError('Unexpected catalog URL: $url');
  }
}

bool _redistributionConfirmed(String text, String identifier) {
  final lower = text.toLowerCase();
  final id = identifier.toLowerCase();
  if (lower.contains('not confirmed') ||
      lower.contains('no license was specified') ||
      lower.contains('license: not specified') ||
      lower.contains('license not specified')) {
    return false;
  }
  const grants = <String>[
    'open font license',
    'apache license',
    'mit license',
    'creative commons',
    'bsd license',
    'gnu general public license',
  ];
  return grants.any(lower.contains) ||
      id.startsWith('ofl') ||
      id.startsWith('mit') ||
      id.startsWith('apache');
}

void _checkMethodNames(List<_Family> families) {
  const reserved = <String>{
    'abstract',
    'as',
    'assert',
    'async',
    'await',
    'break',
    'case',
    'catch',
    'class',
    'config',
    'const',
    'continue',
    'covariant',
    'default',
    'deferred',
    'do',
    'dynamic',
    'else',
    'enum',
    'export',
    'extends',
    'extension',
    'external',
    'factory',
    'false',
    'families',
    'final',
    'finally',
    'for',
    'function',
    'get',
    'getfont',
    'gettexttheme',
    'hide',
    'if',
    'implements',
    'import',
    'in',
    'interface',
    'is',
    'late',
    'library',
    'metadata',
    'mixin',
    'new',
    'null',
    'on',
    'operator',
    'part',
    'pendingfonts',
    'registerlicenses',
    'required',
    'rethrow',
    'return',
    'set',
    'show',
    'static',
    'super',
    'switch',
    'sync',
    'this',
    'throw',
    'true',
    'try',
    'typedef',
    'var',
    'void',
    'while',
    'with',
    'yield',
    'catalogreleaseid',
    'cataloggeneration',
    'asmap',
  };
  final used = <String>{};
  for (final family in families) {
    for (final name in <String>[
      family.methodName,
      '${family.methodName}TextTheme'
    ]) {
      if (reserved.contains(name.toLowerCase()) || used.contains(name)) {
        throw StateError('Cannot generate method $name for ${family.name}.');
      }
      if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(name)) {
        throw StateError('Invalid Dart method name $name for ${family.name}.');
      }
      used.add(name);
    }
  }
}

String _catalogSource({
  required String releaseId,
  required int generation,
  required String fontsSha256,
  required List<_Family> families,
}) {
  final buffer = StringBuffer()
    ..writeln('// Generated by tool/update_catalog.dart. Do not edit by hand.')
    ..writeln('// nidef.et release $releaseId, generation $generation.')
    ..writeln('// fonts.json sha256 $fontsSha256.')
    ..writeln()
    ..writeln("import 'package:flutter/painting.dart';")
    ..writeln()
    ..writeln("import '../nidef_font_family.dart';")
    ..writeln()
    ..writeln('/// Release id of the pinned nidef.et catalog.')
    ..writeln('const String kNidefCatalogReleaseId = ${_dart(releaseId)};')
    ..writeln()
    ..writeln('/// Generation number of [kNidefCatalogReleaseId].')
    ..writeln('const int kNidefCatalogGeneration = $generation;')
    ..writeln()
    ..writeln(
        '/// SHA-256 of the `fonts.json` document these families came from.')
    ..writeln('const String kNidefFontsSha256 = ${_dart(fontsSha256)};')
    ..writeln()
    ..writeln('/// Families pinned from nidef.et, sorted by name.')
    ..writeln(
        'const List<NidefFontFamily> kNidefFontFamilies = <NidefFontFamily>[');
  for (final family in families) {
    buffer.writeln('  NidefFontFamily(');
    buffer.writeln('    name: ${_dart(family.name)},');
    buffer.writeln('    slug: ${_dart(family.slug)},');
    buffer.writeln('    sdkName: ${_dart(family.sdkName)},');
    buffer.writeln('    category: ${_dart(family.category)},');
    buffer.writeln('    description: ${_dart(family.description)},');
    buffer.writeln('    attribution: ${_dart(family.attribution)},');
    buffer.writeln(
        '    designers: <String>[${family.designers.map(_dart).join(', ')}],');
    buffer.writeln('    embeddingAllowed: ${family.embeddingAllowed},');
    buffer.writeln('    license: NidefFontLicense(');
    buffer.writeln('      label: ${_dart(family.license.label)},');
    buffer.writeln('      identifier: ${_dart(family.license.identifier)},');
    buffer.writeln('      url: ${_dart(family.license.url)},');
    buffer.writeln('      sha256: ${_dart(family.license.sha256)},');
    buffer.writeln('      bytes: ${family.license.bytes},');
    buffer.writeln('      text: ${_dart(family.license.text)},');
    buffer.writeln(
        '      redistributionConfirmed: ${family.license.redistributionConfirmed},');
    buffer.writeln('    ),');
    buffer.writeln('    faces: <NidefFontFace>[');
    for (final face in family.faces) {
      buffer.writeln('      NidefFontFace(');
      buffer.writeln('        fontWeight: ${face.fontWeight},');
      buffer.writeln(
          '        fontStyle: ${face.italic ? 'FontStyle.italic' : 'FontStyle.normal'},');
      buffer.writeln('        faceId: ${_dart(face.faceId)},');
      buffer.writeln('        filenamePart: ${_dart(face.filenamePart)},');
      buffer.writeln('        file: ${_fileSource(face.file)},');
      if (face.webFile != null) {
        buffer.writeln('        webFile: ${_fileSource(face.webFile!)},');
      }
      if (face.variationWeight != null) {
        buffer.writeln('        variationWeight: ${face.variationWeight},');
      }
      buffer.writeln('      ),');
    }
    buffer
      ..writeln('    ],')
      ..writeln('  ),');
  }
  buffer.writeln('];');
  return buffer.toString();
}

String _fileSource(_RemoteFile file) {
  return 'NidefFontFile(url: ${_dart(file.url)}, sha256: ${_dart(file.sha256)}, bytes: ${file.bytes}, extension: ${_dart(file.extension)})';
}

String _apiSource(List<_Family> families) {
  final buffer = StringBuffer()
    ..writeln('// Generated by tool/update_catalog.dart. Do not edit by hand.')
    ..writeln()
    ..writeln("import 'package:material_ui/material_ui.dart';")
    ..writeln()
    ..writeln("import '../nidef_font_family.dart';")
    ..writeln("import '../nidef_fonts_base.dart';")
    ..writeln("import '../nidef_fonts_config.dart';")
    ..writeln("import '../nidef_fonts_registry.dart';")
    ..writeln()
    ..writeln('/// Signature of a generated Nidef font method.')
    ..writeln('typedef NidefFontConstructor =')
    ..writeln('    TextStyle Function({')
    ..writeln('      TextStyle? textStyle,')
    ..writeln('      Color? color,')
    ..writeln('      Color? backgroundColor,')
    ..writeln('      double? fontSize,')
    ..writeln('      FontWeight? fontWeight,')
    ..writeln('      FontStyle? fontStyle,')
    ..writeln('      double? letterSpacing,')
    ..writeln('      double? wordSpacing,')
    ..writeln('      TextBaseline? textBaseline,')
    ..writeln('      double? height,')
    ..writeln('      Locale? locale,')
    ..writeln('      Paint? foreground,')
    ..writeln('      Paint? background,')
    ..writeln('      List<Shadow>? shadows,')
    ..writeln('      List<FontFeature>? fontFeatures,')
    ..writeln('      List<FontVariation>? fontVariations,')
    ..writeln('      TextDecoration? decoration,')
    ..writeln('      Color? decorationColor,')
    ..writeln('      TextDecorationStyle? decorationStyle,')
    ..writeln('      double? decorationThickness,')
    ..writeln('    });')
    ..writeln()
    ..writeln(
        '/// Static methods for every family in the pinned nidef.et catalog.')
    ..writeln('abstract final class NidefFonts {')
    ..writeln(
        '  /// Shared configuration. This is the same object as `NidefFontsLite.config`.')
    ..writeln(
        '  static final NidefFontsConfig config = sharedNidefFontsConfig;')
    ..writeln()
    ..writeln('  /// Release id of the pinned nidef.et catalog.')
    ..writeln('  static String get catalogReleaseId => kNidefCatalogReleaseId;')
    ..writeln()
    ..writeln('  /// Catalog generation of [catalogReleaseId].')
    ..writeln('  static int get catalogGeneration => kNidefCatalogGeneration;')
    ..writeln()
    ..writeln('  /// Families shipped in this package, sorted by name.')
    ..writeln(
        '  static List<NidefFontFamily> get families => nidefFontFamilies;')
    ..writeln()
    ..writeln(
        '  /// Resolves [name] by display name, slug, SDK name, or method name.')
    ..writeln(
        '  static NidefFontFamily? metadata(String name) => lookupNidefFontFamily(name);')
    ..writeln()
    ..writeln('  /// Adds each family\'s license text to [LicenseRegistry].')
    ..writeln(
        '  static void registerLicenses() => registerNidefFontLicenses();')
    ..writeln()
    ..writeln('  /// Completes when font loads started so far have finished.')
    ..writeln('  static Future<List<void>> pendingFonts([List<dynamic>? _]) {')
    ..writeln('    return Future.wait(pendingFontFutures);')
    ..writeln('  }')
    ..writeln()
    ..writeln('  /// A [TextStyle] for the Nidef family [fontFamily].')
    ..writeln('  static TextStyle getFont(')
    ..writeln('    String fontFamily, {');
  buffer.write(_namedParams(indent: '    '));
  buffer
    ..writeln('  }) {')
    ..writeln('    return nidefFontsTextStyle(')
    ..writeln('      fontFamily: fontFamily,');
  buffer.write(_namedForward(indent: '      '));
  buffer
    ..writeln('    );')
    ..writeln('  }')
    ..writeln()
    ..writeln('  /// A [TextTheme] whose styles use [fontFamily].')
    ..writeln(
        '  static TextTheme getTextTheme(String fontFamily, [TextTheme? textTheme]) {')
    ..writeln('    return nidefFontsTextTheme(fontFamily, textTheme);')
    ..writeln('  }')
    ..writeln()
    ..writeln('  /// Generated per-family methods, keyed by display name.')
    ..writeln(
        '  static Map<String, NidefFontConstructor> asMap() => _nidefFontConstructors;')
    ..writeln()
    ..writeln(
        '  static const Map<String, NidefFontConstructor> _nidefFontConstructors =')
    ..writeln('      <String, NidefFontConstructor>{');
  for (final family in families) {
    buffer.writeln('        ${_dart(family.name)}: ${family.methodName},');
  }
  buffer
    ..writeln('      };')
    ..writeln();

  for (final family in families) {
    buffer
      ..writeln('  /// ${family.name}, from ${family.url}.')
      ..writeln('  static TextStyle ${family.methodName}({');
    buffer.write(_namedParams(indent: '    '));
    buffer
      ..writeln('  }) {')
      ..writeln('    return nidefFontsTextStyle(')
      ..writeln('      fontFamily: ${_dart(family.name)},');
    buffer.write(_namedForward(indent: '      '));
    buffer
      ..writeln('    );')
      ..writeln('  }')
      ..writeln()
      ..writeln('  /// A text theme that uses ${family.name}.')
      ..writeln(
          '  static TextTheme ${family.methodName}TextTheme([TextTheme? textTheme]) {')
      ..writeln(
          '    return nidefFontsTextTheme(${_dart(family.name)}, textTheme);')
      ..writeln('  }')
      ..writeln();
  }
  buffer.writeln('}');
  return buffer.toString();
}

String _namedParams({required String indent}) {
  const names = <String>[
    'TextStyle? textStyle',
    'Color? color',
    'Color? backgroundColor',
    'double? fontSize',
    'FontWeight? fontWeight',
    'FontStyle? fontStyle',
    'double? letterSpacing',
    'double? wordSpacing',
    'TextBaseline? textBaseline',
    'double? height',
    'Locale? locale',
    'Paint? foreground',
    'Paint? background',
    'List<Shadow>? shadows',
    'List<FontFeature>? fontFeatures',
    'List<FontVariation>? fontVariations',
    'TextDecoration? decoration',
    'Color? decorationColor',
    'TextDecorationStyle? decorationStyle',
    'double? decorationThickness',
  ];
  return names.map((String name) => '$indent$name,\n').join();
}

String _namedForward({required String indent}) {
  const names = <String>[
    'textStyle',
    'color',
    'backgroundColor',
    'fontSize',
    'fontWeight',
    'fontStyle',
    'letterSpacing',
    'wordSpacing',
    'textBaseline',
    'height',
    'locale',
    'foreground',
    'background',
    'shadows',
    'fontFeatures',
    'fontVariations',
    'decoration',
    'decorationColor',
    'decorationStyle',
    'decorationThickness',
  ];
  return names.map((String name) => '$indent$name: $name,\n').join();
}

String _dart(String value) => jsonEncode(value).replaceAll(r'$', r'\$');

class _LicenseBody {
  _LicenseBody(this.text, this.bytes, this.sha256);

  final String text;
  final int bytes;
  final String sha256;
}

class _RemoteFile {
  _RemoteFile(
      {required this.url,
      required this.sha256,
      required this.bytes,
      required this.extension});

  final String url;
  final String sha256;
  final int bytes;
  final String extension;
}

class _License {
  _License(
      {required this.label,
      required this.identifier,
      required this.url,
      required this.sha256,
      required this.bytes});

  final String label;
  final String identifier;
  final String url;
  final String sha256;
  final int bytes;
  String text = '';
  bool redistributionConfirmed = false;
}

class _Face {
  _Face({
    required this.fontWeight,
    required this.italic,
    required this.faceId,
    required this.filenamePart,
    required this.file,
    required this.webFile,
    required this.variationWeight,
    required this.variable,
    required this.stretchDistance,
    required this.order,
  });

  final String fontWeight;
  final bool italic;
  final String faceId;
  final String filenamePart;
  final _RemoteFile file;
  final _RemoteFile? webFile;
  final int? variationWeight;
  final bool variable;
  final int stretchDistance;
  final int order;
}

class _Family {
  _Family({
    required this.name,
    required this.slug,
    required this.sdkName,
    required this.methodName,
    required this.category,
    required this.description,
    required this.attribution,
    required this.designers,
    required this.embeddingAllowed,
    required this.license,
    required this.faces,
  });

  final String name;
  final String slug;
  final String sdkName;
  final String methodName;
  final String category;
  final String description;
  final String attribution;
  final List<String> designers;
  final bool embeddingAllowed;
  final _License license;
  final List<_Face> faces;

  String get url => 'https://nidef.et/fonts/$slug';

  static _Family parse(Map<String, dynamic> json) {
    final name = json['name'] as String;
    final slug = json['slug'] as String;
    final sdkName = json['sdkName'] as String;
    final methodName = _methodName(sdkName, slug);
    final licenseJson = json['license'] as Map<String, dynamic>;
    final licenseFile = licenseJson['file'] as Map<String, dynamic>;
    final faces = _parseFaces(name, json['faces'] as List<dynamic>);
    if (faces.isEmpty) {
      throw StateError('$name has no usable faces.');
    }
    return _Family(
      name: name,
      slug: slug,
      sdkName: sdkName,
      methodName: methodName,
      category: (json['category'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      attribution: (json['attribution'] as String?) ?? '',
      designers: ((json['designers'] as List<dynamic>?) ?? const <dynamic>[])
          .map((Object? designer) => designer.toString())
          .toList(),
      embeddingAllowed: json['embeddingAllowed'] != false,
      license: _License(
        label: (licenseJson['label'] as String?) ?? '',
        identifier: (licenseJson['identifier'] as String?) ?? '',
        url: licenseFile['url'] as String,
        sha256: (licenseFile['sha256'] as String).toLowerCase(),
        bytes: licenseFile['bytes'] as int,
      ),
      faces: faces,
    );
  }
}

List<_Face> _parseFaces(String familyName, List<dynamic> rawFaces) {
  final candidates = <_Face>[];
  var order = 0;
  for (final raw in rawFaces) {
    final face = raw as Map<String, dynamic>;
    final coordinates =
        face['coordinates'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final kind = (coordinates['kind'] as String?) ?? 'static';
    final sources = (face['sources'] as List<dynamic>?) ?? const <dynamic>[];
    final file = _pickFile(familyName, sources, const <String>['ttf', 'otf'],
        requiredFile: true);
    final web = _pickFile(familyName, sources, const <String>['woff2', 'woff'],
        requiredFile: false);
    final faceId = face['id'] as String;
    final stretch = (coordinates['stretch'] as num?)?.round() ?? 100;
    if (kind == 'variable') {
      final instances = _variableInstances(coordinates);
      for (final instance in instances) {
        candidates.add(
          _candidate(
            familyName: familyName,
            faceId: faceId,
            weight: instance,
            italic: false,
            file: file!,
            web: web,
            variationWeight: instance,
            variable: true,
            stretchDistance: (stretch - 100).abs(),
            order: order++,
          ),
        );
      }
      continue;
    }
    final style = ((coordinates['style'] as String?) ?? 'normal').toLowerCase();
    final italic = style == 'italic' || style == 'oblique';
    final weight = _staticWeight(coordinates['weight'] as num?, faceId);
    candidates.add(
      _candidate(
        familyName: familyName,
        faceId: faceId,
        weight: weight,
        italic: italic,
        file: file!,
        web: web,
        variationWeight: null,
        variable: false,
        stretchDistance: (stretch - 100).abs(),
        order: order++,
      ),
    );
  }

  final best = <String, _Face>{};
  for (final candidate in candidates) {
    final key = '${candidate.fontWeight}-${candidate.italic}';
    final current = best[key];
    if (current == null || _prefer(candidate, current)) {
      best[key] = candidate;
    }
  }
  final faces = best.values.toList()
    ..sort((a, b) {
      final byWeight = a.fontWeight.compareTo(b.fontWeight);
      if (byWeight != 0) {
        return byWeight;
      }
      return a.italic == b.italic ? 0 : (a.italic ? 1 : -1);
    });
  return faces;
}

bool _prefer(_Face candidate, _Face current) {
  if (candidate.variable != current.variable) {
    return !candidate.variable;
  }
  if (candidate.stretchDistance != current.stretchDistance) {
    return candidate.stretchDistance < current.stretchDistance;
  }
  return candidate.order < current.order;
}

_Face _candidate({
  required String familyName,
  required String faceId,
  required int weight,
  required bool italic,
  required _RemoteFile file,
  required _RemoteFile? web,
  required int? variationWeight,
  required bool variable,
  required int stretchDistance,
  required int order,
}) {
  return _Face(
    fontWeight: _fontWeightName(weight),
    italic: italic,
    faceId: faceId,
    filenamePart: _filenamePart(weight, italic),
    file: file,
    webFile: web,
    variationWeight: variationWeight,
    variable: variable,
    stretchDistance: stretchDistance,
    order: order,
  );
}

List<int> _variableInstances(Map<String, dynamic> coordinates) {
  final instances =
      (coordinates['namedInstances'] as List<dynamic>?) ?? const <dynamic>[];
  final weights = <int>[];
  for (final raw in instances) {
    final instance = raw as Map<String, dynamic>;
    final values =
        instance['values'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final wght = values['wght'];
    if (wght is num) {
      weights.add(_snapWeight(wght.round()));
    }
  }
  if (weights.isNotEmpty) {
    return weights;
  }
  final axes = (coordinates['axes'] as List<dynamic>?) ?? const <dynamic>[];
  for (final raw in axes) {
    final axis = raw as Map<String, dynamic>;
    if (axis['tag'] == 'wght' && axis['default'] is num) {
      return <int>[_snapWeight((axis['default'] as num).round())];
    }
  }
  return const <int>[400];
}

int _staticWeight(num? coordinate, String faceId) {
  if (coordinate != null) {
    final rounded = coordinate.round();
    if (rounded >= 100 && rounded <= 900 && rounded % 100 == 0) {
      return rounded;
    }
  }
  final fromId = int.tryParse(faceId.split('-').last);
  if (fromId != null && fromId >= 100 && fromId <= 900 && fromId % 100 == 0) {
    return fromId;
  }
  if (coordinate != null) {
    return _snapWeight(coordinate.round());
  }
  return 400;
}

int _snapWeight(int weight) {
  final snapped = ((weight / 100).round() * 100).clamp(100, 900);
  return snapped.toInt();
}

String _fontWeightName(int weight) => 'FontWeight.w$weight';

String _methodName(String sdkName, String slug) {
  final identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  if (sdkName.endsWith('Font') && sdkName.length > 4) {
    final raw = sdkName.substring(0, sdkName.length - 4);
    final method = raw[0].toLowerCase() + raw.substring(1);
    if (identifier.hasMatch(method)) {
      return method;
    }
  }
  if (sdkName.isNotEmpty) {
    final direct = sdkName[0].toLowerCase() + sdkName.substring(1);
    if (identifier.hasMatch(direct)) {
      return direct;
    }
  }
  final parts = slug
      .split(RegExp(r'[^A-Za-z0-9]+'))
      .where((String part) => part.isNotEmpty);
  final buffer = StringBuffer();
  var first = true;
  for (final part in parts) {
    if (first) {
      buffer.write(part.toLowerCase());
      first = false;
    } else {
      buffer.write(part[0].toUpperCase() + part.substring(1).toLowerCase());
    }
  }
  final fromSlug = buffer.toString();
  if (identifier.hasMatch(fromSlug)) {
    return fromSlug;
  }
  throw StateError('Cannot build a Dart method name from $sdkName / $slug');
}

String _filenamePart(int weight, bool italic) {
  const parts = <int, String>{
    100: 'Thin',
    200: 'ExtraLight',
    300: 'Light',
    400: 'Regular',
    500: 'Medium',
    600: 'SemiBold',
    700: 'Bold',
    800: 'ExtraBold',
    900: 'Black',
  };
  final prefix = parts[weight] ?? 'Regular';
  if (!italic) {
    return prefix;
  }
  return prefix == 'Regular' ? 'Italic' : '${prefix}Italic';
}

_RemoteFile? _pickFile(
  String familyName,
  List<dynamic> sources,
  List<String> formats, {
  required bool requiredFile,
}) {
  Map<String, dynamic>? picked;
  for (final format in formats) {
    for (final raw in sources) {
      final source = raw as Map<String, dynamic>;
      if (source['format'] == format && source['role'] == 'download') {
        picked = source;
        break;
      }
    }
    if (picked != null) {
      break;
    }
  }
  if (picked == null) {
    for (final format in formats) {
      for (final raw in sources) {
        final source = raw as Map<String, dynamic>;
        if (source['format'] == format) {
          picked = source;
          break;
        }
      }
      if (picked != null) {
        break;
      }
    }
  }
  if (picked == null) {
    if (!requiredFile) {
      return null;
    }
    throw StateError('$familyName is missing a ${formats.join('/')} file.');
  }
  final artifact = picked['artifact'] as Map<String, dynamic>;
  final url = artifact['url'] as String;
  _requireNidefUrl(url);
  final format = picked['format'] as String;
  return _RemoteFile(
    url: url,
    sha256: (artifact['sha256'] as String).toLowerCase(),
    bytes: artifact['bytes'] as int,
    extension: format,
  );
}
