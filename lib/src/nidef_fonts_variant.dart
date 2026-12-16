import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart' show FontStyle, FontWeight;

/// A weight and style pair used to pick a Nidef face.
@immutable
class NidefFontsVariant {
  /// Creates a variant.
  const NidefFontsVariant({required this.fontWeight, required this.fontStyle});

  /// Creates a variant from a filename stem such as `BoldItalic`.
  NidefFontsVariant.fromApiFilenamePart(String filenamePart)
      : fontWeight = _weightFromFilenamePart(filenamePart),
        fontStyle = filenamePart.contains('Italic')
            ? FontStyle.italic
            : FontStyle.normal;

  /// Font weight of this variant.
  final FontWeight fontWeight;

  /// Font style of this variant.
  final FontStyle fontStyle;

  /// Filename stem, such as `Regular`, `Italic`, `Bold`, or `BoldItalic`.
  String toApiFilenamePart() {
    final weightPrefix = _filenameWeightParts[fontWeight] ??
        _filenameWeightParts[FontWeight.w400]!;
    if (fontStyle != FontStyle.italic) {
      return weightPrefix;
    }
    if (weightPrefix == 'Regular') {
      return 'Italic';
    }
    return '${weightPrefix}Italic';
  }

  /// Variant key used in the loaded font family name.
  ///
  /// `regular`, `italic`, `700`, and `700italic` match the google_fonts keys.
  @override
  String toString() {
    final weight = fontWeight == FontWeight.w400 ? '' : '${fontWeight.value}';
    final style = fontStyle == FontStyle.italic
        ? 'italic'
        : (weight.isEmpty ? 'regular' : '');
    return '$weight$style';
  }

  @override
  int get hashCode => Object.hash(fontWeight, fontStyle);

  @override
  bool operator ==(Object other) {
    return other is NidefFontsVariant &&
        other.fontWeight == fontWeight &&
        other.fontStyle == fontStyle;
  }
}

/// Picks the face whose weight and style are nearest to [source].
///
/// The score matches the minikin rule used by google_fonts: each 100 of weight
/// difference costs 1, and a style mismatch costs 2.
NidefFontsVariant closestNidefVariant(
    NidefFontsVariant source, Iterable<NidefFontsVariant> variants) {
  NidefFontsVariant? best;
  var bestScore = 1 << 30;
  for (final variant in variants) {
    var score =
        (source.fontWeight.value - variant.fontWeight.value).abs() ~/ 100;
    if (source.fontStyle != variant.fontStyle) {
      score += 2;
    }
    if (score < bestScore) {
      bestScore = score;
      best = variant;
    }
  }
  if (best == null) {
    throw StateError(
        'Cannot match a font variant because the family has no faces.');
  }
  return best;
}

FontWeight _weightFromFilenamePart(String filenamePart) {
  if (filenamePart.contains('Thin')) {
    return FontWeight.w100;
  }
  if (filenamePart.contains('ExtraLight')) {
    return FontWeight.w200;
  }
  if (filenamePart.contains('Light')) {
    return FontWeight.w300;
  }
  if (filenamePart.contains('Medium')) {
    return FontWeight.w500;
  }
  if (filenamePart.contains('SemiBold')) {
    return FontWeight.w600;
  }
  if (filenamePart.contains('ExtraBold')) {
    return FontWeight.w800;
  }
  if (filenamePart.contains('Bold')) {
    return FontWeight.w700;
  }
  if (filenamePart.contains('Black')) {
    return FontWeight.w900;
  }
  return FontWeight.w400;
}

final Map<FontWeight, String> _filenameWeightParts = <FontWeight, String>{
  FontWeight.w100: 'Thin',
  FontWeight.w200: 'ExtraLight',
  FontWeight.w300: 'Light',
  FontWeight.w400: 'Regular',
  FontWeight.w500: 'Medium',
  FontWeight.w600: 'SemiBold',
  FontWeight.w700: 'Bold',
  FontWeight.w800: 'ExtraBold',
  FontWeight.w900: 'Black',
};

/// Filename stem for a numeric Flutter weight and italic flag.
String nidefFilenamePart(
    {required FontWeight fontWeight, required bool italic}) {
  return NidefFontsVariant(
    fontWeight: fontWeight,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
  ).toApiFilenamePart();
}
