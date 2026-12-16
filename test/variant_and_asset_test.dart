import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nidef_fonts/src/nidef_font_family.dart';
import 'package:nidef_fonts/src/nidef_fonts_base.dart';
import 'package:nidef_fonts/src/nidef_fonts_variant.dart';

void main() {
  test('filename parts follow the google_fonts weight names', () {
    expect(
      const NidefFontsVariant(
              fontWeight: FontWeight.w400, fontStyle: FontStyle.normal)
          .toApiFilenamePart(),
      'Regular',
    );
    expect(
      const NidefFontsVariant(
              fontWeight: FontWeight.w400, fontStyle: FontStyle.italic)
          .toApiFilenamePart(),
      'Italic',
    );
    expect(
      const NidefFontsVariant(
              fontWeight: FontWeight.w700, fontStyle: FontStyle.normal)
          .toApiFilenamePart(),
      'Bold',
    );
    expect(
      const NidefFontsVariant(
              fontWeight: FontWeight.w700, fontStyle: FontStyle.italic)
          .toApiFilenamePart(),
      'BoldItalic',
    );
    expect(
      const NidefFontsVariant(
              fontWeight: FontWeight.w200, fontStyle: FontStyle.normal)
          .toString(),
      '200',
    );
  });

  test('closest variant prefers weight, then style', () {
    final faces = <NidefFontsVariant>[
      const NidefFontsVariant(
          fontWeight: FontWeight.w400, fontStyle: FontStyle.normal),
      const NidefFontsVariant(
          fontWeight: FontWeight.w700, fontStyle: FontStyle.normal),
      const NidefFontsVariant(
          fontWeight: FontWeight.w400, fontStyle: FontStyle.italic),
    ];

    expect(
      closestNidefVariant(
        const NidefFontsVariant(
            fontWeight: FontWeight.w900, fontStyle: FontStyle.normal),
        faces,
      ).fontWeight,
      FontWeight.w700,
    );
    expect(
      closestNidefVariant(
        const NidefFontsVariant(
            fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
        faces,
      ),
      const NidefFontsVariant(
          fontWeight: FontWeight.w400, fontStyle: FontStyle.italic),
    );
  });

  test('asset lookup accepts family stems and catalog face ids', () {
    const family = NidefFontFamily(
      name: 'Adwa',
      slug: 'adwa',
      sdkName: 'AdwaFont',
      category: 'serif',
      description: '',
      attribution: '',
      designers: <String>[],
      embeddingAllowed: true,
      license: NidefFontLicense(
        label: 'test',
        identifier: 'LicenseRef-Test',
        url: 'https://nidef.et/license',
        sha256: 'abc',
        bytes: 1,
        text: 'test',
        redistributionConfirmed: false,
      ),
      faces: <NidefFontFace>[],
    );
    const face = NidefFontFace(
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
      faceId: 'normal-400',
      filenamePart: 'Regular',
      file: NidefFontFile(
        url: 'https://nidef.et/font.ttf',
        sha256: 'abc',
        bytes: 1,
        extension: 'ttf',
      ),
    );

    expect(
      findNidefFontAssetPath(
        family: family,
        face: face,
        manifest: const <String>[
          'fonts/Adwa-Regular.ttf',
          'fonts/Adwa-Bold.ttf'
        ],
        isWeb: false,
      ),
      'fonts/Adwa-Regular.ttf',
    );
    expect(
      findNidefFontAssetPath(
        family: family,
        face: face,
        manifest: const <String>['assets/nidef_fonts/adwa/normal-400.otf'],
        isWeb: false,
      ),
      'assets/nidef_fonts/adwa/normal-400.otf',
    );
    expect(
      findNidefFontAssetPath(
        family: family,
        face: face,
        manifest: const <String>[
          'fonts/adwa-regular.ttf',
          'fonts/adwa-regular.woff2'
        ],
        isWeb: true,
      ),
      'fonts/adwa-regular.woff2',
    );
    expect(
      findNidefFontAssetPath(
        family: family,
        face: face,
        manifest: const <String>['fonts/Other-Regular.ttf'],
        isWeb: false,
      ),
      isNull,
    );
  });
}
