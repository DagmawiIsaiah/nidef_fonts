import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'nidef_font_family.dart';
import 'nidef_fonts_base.dart';
import 'nidef_fonts_config.dart';
import 'nidef_fonts_registry.dart';

/// Dynamic Nidef font API.
///
/// Import `package:nidef_fonts/nidef_fonts_lite.dart` when you only call
/// [getFont] and [getTextTheme]. That library does not include the generated
/// per-family methods.
abstract final class NidefFontsLite {
  /// Shared configuration. This is the same object as `NidefFonts.config`.
  static final NidefFontsConfig config = sharedNidefFontsConfig;

  /// Release id of the pinned nidef.et catalog.
  static String get catalogReleaseId => kNidefCatalogReleaseId;

  /// Catalog generation of [catalogReleaseId].
  static int get catalogGeneration => kNidefCatalogGeneration;

  /// Families shipped in this package, sorted by name.
  static List<NidefFontFamily> get families => nidefFontFamilies;

  /// Resolves [name] by display name, slug, SDK name, or method name.
  static NidefFontFamily? metadata(String name) => lookupNidefFontFamily(name);

  /// Adds each family's license text to [LicenseRegistry].
  static void registerLicenses() => registerNidefFontLicenses();

  /// Completes when font loads started so far have finished.
  ///
  /// Pass styles that were already created so the call site keeps a reference
  /// to the work that should be finished:
  ///
  /// ```dart
  /// await NidefFontsLite.pendingFonts(<TextStyle>[
  ///   NidefFontsLite.getFont('Adwa'),
  /// ]);
  /// ```
  static Future<List<void>> pendingFonts([List<dynamic>? _]) {
    return Future.wait(pendingFontFutures);
  }

  /// A [TextStyle] that uses the Nidef family [fontFamily].
  ///
  /// [fontFamily] may be the display name (`Adwa`), the slug (`adwa`), or the
  /// SDK name (`AdwaFont`).
  static TextStyle getFont(
    String fontFamily, {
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
    List<ui.Shadow>? shadows,
    List<ui.FontFeature>? fontFeatures,
    List<ui.FontVariation>? fontVariations,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
    double? decorationThickness,
  }) {
    return nidefFontsTextStyle(
      fontFamily: fontFamily,
      textStyle: textStyle,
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
  }

  /// A [TextTheme] whose styles use [fontFamily].
  static TextTheme getTextTheme(String fontFamily, [TextTheme? textTheme]) {
    return nidefFontsTextTheme(fontFamily, textTheme);
  }
}
