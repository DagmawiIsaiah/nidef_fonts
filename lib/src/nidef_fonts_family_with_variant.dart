import 'nidef_fonts_variant.dart';

/// A Nidef family plus the face selected for a text style.
class NidefFontsFamilyWithVariant {
  /// Creates a family and variant pair.
  const NidefFontsFamilyWithVariant(
      {required this.family, required this.variant});

  /// Display name of the family.
  final String family;

  /// Selected weight and style.
  final NidefFontsVariant variant;

  /// Asset stem, such as `Adwa-Regular` or `Adwa-BoldItalic`.
  String toApiFilenamePrefix() => '$family-${variant.toApiFilenamePart()}';

  /// Font family passed to [FontLoader]. Unique per face.
  @override
  String toString() => '${family}_$variant';
}
