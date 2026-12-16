import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nidef_fonts/nidef_fonts.dart';
import 'package:nidef_fonts/src/nidef_fonts_base.dart';

void main() {
  setUp(() {
    NidefFonts.config.allowRuntimeFetching = false;
    NidefFonts.config.httpClient = null;
    resetNidefFontsStateForTest();
  });

  tearDown(() async {
    try {
      await NidefFonts.pendingFonts();
    } on Object {
      // Loads fail closed in these tests because runtime fetching is disabled.
    }
    resetNidefFontsStateForTest();
    NidefFonts.config.allowRuntimeFetching = true;
  });

  test('pins a non-empty nidef.et catalog', () {
    expect(NidefFonts.catalogReleaseId, isNotEmpty);
    expect(NidefFonts.catalogGeneration, greaterThan(0));
    expect(NidefFonts.families.length, greaterThan(50));
    expect(NidefFonts.asMap().length, NidefFonts.families.length);
    for (final family in NidefFonts.families) {
      expect(family.faces, isNotEmpty);
      expect(family.url, startsWith('https://nidef.et/fonts/'));
      expect(NidefFonts.metadata(family.name)?.slug, family.slug);
      expect(NidefFonts.metadata(family.slug)?.name, family.name);
      expect(NidefFonts.metadata(family.sdkName)?.name, family.name);
      expect(family.license.text, isNotEmpty);
      final bytes = utf8.encode(family.license.text);
      expect(bytes.length, family.license.bytes);
      expect(sha256.convert(bytes).toString(), family.license.sha256);
      for (final face in family.faces) {
        expect(face.file.url, startsWith('https://nidef.et/'));
        expect(face.file.sha256, hasLength(64));
        expect(face.file.bytes, greaterThan(0));
      }
    }
  });

  test('named methods and getFont select the nearest face', () {
    expect(
        NidefFonts.metadata('Adwa')!.license.redistributionConfirmed, isFalse);
    expect(NidefFonts.adwa().fontFamily, 'Adwa_regular');
    expect(NidefFonts.adwa(fontWeight: FontWeight.w900).fontFamily, 'Adwa_700');
    expect(NidefFonts.getFont('ADWA').fontFamily, 'Adwa_regular');
    expect(NidefFonts.getFont('adwa', fontSize: 18).fontSize, 18);

    expect(NidefFonts.getFont('Semayawi').fontFamily, 'Semayawi_regular');
    expect(
      NidefFonts.getFont('Nokia Pure Headline Ultra Light').fontFamily,
      'Nokia Pure Headline Ultra Light_200',
    );
    expect(
      NidefFonts.getFont(
        'Mulat Abay',
        fontWeight: FontWeight.w700,
        fontStyle: FontStyle.italic,
      ).fontFamily,
      'Mulat Abay_700italic',
    );

    final menbere = NidefFonts.menbere(fontWeight: FontWeight.w500);
    expect(menbere.fontFamily, 'Menbere_500');
    expect(menbere.fontVariations,
        <FontVariation>[const FontVariation('wght', 500)]);

    final theme = NidefFonts.adwaTextTheme();
    expect(theme.bodyLarge?.fontFamily, contains('Adwa'));
    expect(theme.titleLarge?.fontFamily, contains('Adwa'));
  });

  test('unknown families fail before any download', () {
    expect(() => NidefFonts.getFont('Not A Real Nidef Family'),
        throwsArgumentError);
  });

  test('a mismatched download is rejected', () async {
    final client = _FakeClient(<int>[1, 2, 3, 4]);
    NidefFonts.config
      ..allowRuntimeFetching = true
      ..httpClient = client;
    resetNidefFontsStateForTest();

    NidefFonts.adwa();
    await expectLater(NidefFonts.pendingFonts(), throwsA(isA<Exception>()));
    expect(client.uris, isNotEmpty);
    expect(client.uris.single.host, 'nidef.et');
    expect(client.uris.single.path, contains('normal-400.ttf'));
  });
}

class _FakeClient extends http.BaseClient {
  _FakeClient(this.bytes);

  final List<int> bytes;
  final List<Uri> uris = <Uri>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    uris.add(request.url);
    return http.StreamedResponse(Stream<List<int>>.value(bytes), 200);
  }
}
