/// Dynamic entry point for fonts from [nidef.et](https://nidef.et/).
///
/// Use this library instead of `package:nidef_fonts/nidef_fonts.dart` when the
/// application looks families up by name and does not call the generated
/// per-family methods.
library;

export 'src/nidef_font_family.dart'
    show NidefFontFace, NidefFontFamily, NidefFontFile, NidefFontLicense;
export 'src/nidef_fonts_config.dart' show NidefFontsConfig;
export 'src/nidef_fonts_lite.dart' show NidefFontsLite;
