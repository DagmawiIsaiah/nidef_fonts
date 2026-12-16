import 'dart:async';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'file_io.dart' if (dart.library.io) 'file_io_desktop_and_mobile.dart'
    as file_io;
import 'nidef_font_family.dart';
import 'nidef_fonts_config.dart';
import 'nidef_fonts_family_with_variant.dart';
import 'nidef_fonts_registry.dart';
import 'nidef_fonts_variant.dart';

final Set<String> _loadedFonts = <String>{};
final Set<String> _licenseWarnings = <String>{};

/// Futures for font files that are still loading.
final Set<Future<void>> pendingFontFutures = <Future<void>>{};

final http.Client _httpClient = http.Client();

/// Asset manifest override used by tests. Production loads [rootBundle].
@visibleForTesting
AssetManifest? nidefAssetManifest;

var _manifestLookupFailed = false;

/// Drops loaded-font bookkeeping so tests can load a family again.
@visibleForTesting
void resetNidefFontsStateForTest() {
  _loadedFonts.clear();
  pendingFontFutures.clear();
  _licenseWarnings.clear();
  nidefAssetManifest = null;
  _manifestLookupFailed = false;
}

/// Builds a [TextStyle] for [fontFamily], loading the chosen face.
TextStyle nidefFontsTextStyle({
  required String fontFamily,
  TextStyle? textStyle,
  Color? color,
  Color? backgroundColor,
  double? fontSize,
  FontWeight? fontWeight,
  FontStyle? fontStyle,
  double? letterSpacing,
  double? wordSpacing,
  TextBaseline? textBaseline,
  double? height,
  Locale? locale,
  Paint? foreground,
  Paint? background,
  List<Shadow>? shadows,
  List<FontFeature>? fontFeatures,
  List<FontVariation>? fontVariations,
  TextDecoration? decoration,
  Color? decorationColor,
  TextDecorationStyle? decorationStyle,
  double? decorationThickness,
}) {
  final family = _requireFamily(fontFamily);
  textStyle ??= const TextStyle();
  textStyle = textStyle.copyWith(
    color: color,
    backgroundColor: backgroundColor,
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    letterSpacing: letterSpacing,
    wordSpacing: wordSpacing,
    textBaseline: textBaseline,
    height: height,
    locale: locale,
    foreground: foreground,
    background: background,
    shadows: shadows,
    fontFeatures: fontFeatures,
    fontVariations: fontVariations,
    decoration: decoration,
    decorationColor: decorationColor,
    decorationStyle: decorationStyle,
    decorationThickness: decorationThickness,
  );

  final requested = NidefFontsVariant(
    fontWeight: textStyle.fontWeight ?? FontWeight.w400,
    fontStyle: textStyle.fontStyle ?? FontStyle.normal,
  );
  final matchedVariant = closestNidefVariant(
    requested,
    family.faces.map(
      (NidefFontFace face) => NidefFontsVariant(
          fontWeight: face.fontWeight, fontStyle: face.fontStyle),
    ),
  );
  final face = family.faces.firstWhere(
    (NidefFontFace candidate) =>
        candidate.fontWeight == matchedVariant.fontWeight &&
        candidate.fontStyle == matchedVariant.fontStyle,
  );
  final familyWithVariant = NidefFontsFamilyWithVariant(
    family: family.name,
    variant: matchedVariant,
  );
  final file = _fileForFace(face, isWeb: kIsWeb);

  final loading = loadNidefFont(
    family: family,
    familyWithVariant: familyWithVariant,
    face: face,
    file: file,
  );
  pendingFontFutures.add(loading);
  loading.whenComplete(() => pendingFontFutures.remove(loading)).ignore();

  final variations = textStyle.fontVariations;
  final resolvedVariations = (variations == null || variations.isEmpty) &&
          face.variationWeight != null
      ? <FontVariation>[FontVariation('wght', face.variationWeight!.toDouble())]
      : variations;

  return textStyle.copyWith(
    fontFamily: familyWithVariant.toString(),
    fontFamilyFallback: <String>[family.name],
    fontVariations: resolvedVariations,
  );
}

/// Applies [fontFamily] to every style in [textTheme].
TextTheme nidefFontsTextTheme(String fontFamily, [TextTheme? textTheme]) {
  textTheme ??= ThemeData.light().textTheme;
  TextStyle apply(TextStyle? style) =>
      nidefFontsTextStyle(fontFamily: fontFamily, textStyle: style);
  return textTheme.copyWith(
    displayLarge: apply(textTheme.displayLarge),
    displayMedium: apply(textTheme.displayMedium),
    displaySmall: apply(textTheme.displaySmall),
    headlineLarge: apply(textTheme.headlineLarge),
    headlineMedium: apply(textTheme.headlineMedium),
    headlineSmall: apply(textTheme.headlineSmall),
    titleLarge: apply(textTheme.titleLarge),
    titleMedium: apply(textTheme.titleMedium),
    titleSmall: apply(textTheme.titleSmall),
    bodyLarge: apply(textTheme.bodyLarge),
    bodyMedium: apply(textTheme.bodyMedium),
    bodySmall: apply(textTheme.bodySmall),
    labelLarge: apply(textTheme.labelLarge),
    labelMedium: apply(textTheme.labelMedium),
    labelSmall: apply(textTheme.labelSmall),
  );
}

/// Loads [file] for [familyWithVariant] if it is not already loaded.
@visibleForTesting
Future<void> loadNidefFont({
  required NidefFontFamily family,
  required NidefFontsFamilyWithVariant familyWithVariant,
  required NidefFontFace face,
  required NidefFontFile file,
}) async {
  final familyKey = familyWithVariant.toString();
  if (_loadedFonts.contains(familyKey)) {
    return;
  }
  _loadedFonts.add(familyKey);
  final filename = familyWithVariant.toApiFilenamePrefix();

  try {
    if (!family.embeddingAllowed) {
      throw StateError(
        'nidef.et does not allow embedding "${family.name}". '
        'See ${family.license.url}.',
      );
    }
    _warnIfLicenseUnclear(family);

    final assetPath = findNidefFontAssetPath(
      family: family,
      face: face,
      manifest: await _assetPaths(),
      isWeb: kIsWeb,
    );
    if (assetPath != null) {
      await _loadBytes(familyKey, rootBundle.load(assetPath));
      return;
    }

    final cached = file_io.loadFontFromDeviceFileSystem(
      name: familyKey,
      fileHash: file.sha256,
      extension: file.extension,
    );
    if (await cached != null) {
      await _loadBytes(familyKey, cached);
      return;
    }

    if (!sharedNidefFontsConfig.allowRuntimeFetching) {
      throw Exception(
        'NidefFonts.config.allowRuntimeFetching is false but $filename was not '
        'found in the application assets. Bundle ${family.slug}/${face.faceId}.${file.extension} '
        'or $filename.${file.extension} in a folder listed under flutter.assets.',
      );
    }

    final bytes = await _fetchFont(file);
    if (!file_io.isTest) {
      unawaited(
        file_io
            .saveFontToDeviceFileSystem(
          name: familyKey,
          fileHash: file.sha256,
          extension: file.extension,
          bytes: bytes,
        )
            .catchError((Object error) {
          debugPrint('nidef_fonts could not cache $filename: $error');
          return Future<void>.value();
        }),
      );
    }
    await _loadBytes(
        familyKey, Future<ByteData>.value(ByteData.sublistView(bytes)));
  } catch (error) {
    _loadedFonts.remove(familyKey);
    debugPrint(
      'nidef_fonts could not load $filename because the following exception occurred:\n$error',
    );
    if (file_io.isTest) {
      debugPrint(
        'If this happened in a test, set NidefFonts.config.httpClient or bundle the font asset. '
        'See the nidef_fonts example tests.',
      );
    } else if (file_io.isMacOS || file_io.isAndroid) {
      debugPrint(
        'See https://docs.flutter.dev/data-and-backend/networking#platform-notes '
        'if the device blocked the download.',
      );
    }
    rethrow;
  }
}

/// Returns the asset path for [face], or null when the manifest has no match.
@visibleForTesting
String? findNidefFontAssetPath({
  required NidefFontFamily family,
  required NidefFontFace face,
  required List<String>? manifest,
  required bool isWeb,
}) {
  if (manifest == null) {
    return null;
  }
  final extensions = isWeb
      ? const <String>['.woff2', '.woff', '.ttf', '.otf']
      : const <String>['.ttf', '.otf', '.woff2', '.woff'];
  final suffixes = <String>[
    '${family.name}-${face.filenamePart}'.toLowerCase(),
    '${family.slug}/${face.faceId}'.toLowerCase(),
    '${family.slug}-${face.faceId}'.toLowerCase(),
  ];
  for (final extension in extensions) {
    for (final asset in manifest) {
      final normalized = asset.replaceAll('\\', '/').toLowerCase();
      if (!normalized.endsWith(extension)) {
        continue;
      }
      final withoutExtension =
          normalized.substring(0, normalized.length - extension.length);
      for (final suffix in suffixes) {
        if (withoutExtension.endsWith(suffix)) {
          return asset;
        }
      }
    }
  }
  return null;
}

NidefFontFamily _requireFamily(String fontFamily) {
  final family = lookupNidefFontFamily(fontFamily);
  if (family == null) {
    throw ArgumentError.value(
      fontFamily,
      'fontFamily',
      'is not in the nidef.et catalog pinned by this version of nidef_fonts.',
    );
  }
  return family;
}

NidefFontFile _fileForFace(NidefFontFace face, {required bool isWeb}) {
  if (isWeb && face.webFile != null) {
    return face.webFile!;
  }
  return face.file;
}

void _warnIfLicenseUnclear(NidefFontFamily family) {
  if (family.license.redistributionConfirmed ||
      !_licenseWarnings.add(family.name)) {
    return;
  }
  debugPrint(
    'nidef_fonts: "${family.name}" does not confirm redistribution rights. '
    'Review ${family.license.url} before shipping it in an app.',
  );
}

Future<List<String>?> _assetPaths() async {
  if (_manifestLookupFailed) {
    return null;
  }
  try {
    nidefAssetManifest ??= await AssetManifest.loadFromAssetBundle(rootBundle);
    return nidefAssetManifest!.listAssets();
  } on Object {
    _manifestLookupFailed = true;
    return null;
  }
}

Future<void> _loadBytes(String familyKey, Future<ByteData?> bytesFuture) async {
  final bytes = await bytesFuture;
  if (bytes == null) {
    return;
  }
  final loader = FontLoader(familyKey);
  loader.addFont(Future<ByteData>.value(bytes));
  await loader.load();
}

Future<Uint8List> _fetchFont(NidefFontFile file) async {
  final uri = Uri.tryParse(file.url);
  if (uri == null || uri.scheme != 'https' || uri.host != 'nidef.et') {
    throw Exception(
        'Refusing to fetch a font outside https://nidef.et: ${file.url}');
  }
  final client = sharedNidefFontsConfig.httpClient ?? _httpClient;
  final http.Response response;
  try {
    response = await client.get(uri);
  } on Object catch (error) {
    throw Exception('Failed to load font ${file.url}: $error');
  }
  final resolved = response.request?.url;
  if (resolved != null &&
      (resolved.scheme != 'https' || resolved.host != 'nidef.et')) {
    throw Exception(
        'Refusing to follow a font redirect outside https://nidef.et: $resolved');
  }
  if (response.statusCode != 200) {
    throw Exception(
        'Failed to load font ${file.url} (HTTP ${response.statusCode}).');
  }
  final bytes = Uint8List.fromList(response.bodyBytes);
  final actualHash = sha256.convert(bytes).toString();
  if (bytes.length != file.bytes || actualHash != file.sha256.toLowerCase()) {
    throw Exception(
        'File from ${file.url} did not match the catalog length and SHA-256.');
  }
  return bytes;
}
