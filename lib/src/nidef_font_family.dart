import 'dart:ui' show FontStyle, FontWeight;

/// A font file published by the nidef.et catalog.
class NidefFontFile {
  /// Creates a description of a font file.
  const NidefFontFile({
    required this.url,
    required this.sha256,
    required this.bytes,
    required this.extension,
  });

  /// Absolute `https://nidef.et/...` URL of the file.
  final String url;

  /// Lowercase SHA-256 hex digest advertised by the catalog.
  final String sha256;

  /// Advertised file length, in bytes.
  final int bytes;

  /// File extension without the leading dot, such as `ttf` or `woff2`.
  final String extension;
}

/// Terms published for one Nidef family.
class NidefFontLicense {
  /// Creates a license record.
  const NidefFontLicense({
    required this.label,
    required this.identifier,
    required this.url,
    required this.sha256,
    required this.bytes,
    required this.text,
    required this.redistributionConfirmed,
  });

  /// Short catalog label, such as `License not specified`.
  final String label;

  /// SPDX identifier, or a `LicenseRef-*` reference.
  final String identifier;

  /// URL of the license file in the catalog.
  final String url;

  /// Lowercase SHA-256 hex digest of [text] encoded as UTF-8.
  final String sha256;

  /// UTF-8 length of [text].
  final int bytes;

  /// Full license or notice text from the catalog.
  final String text;

  /// Whether the notice grants redistribution.
  ///
  /// This is false when Nidef says a license was not specified or that
  /// redistribution rights are not confirmed. Review [text] before shipping
  /// a family inside an application.
  final bool redistributionConfirmed;
}

/// One static face, or one named instance of a variable face.
class NidefFontFace {
  /// Creates a face description.
  const NidefFontFace({
    required this.fontWeight,
    required this.fontStyle,
    required this.faceId,
    required this.filenamePart,
    required this.file,
    this.webFile,
    this.variationWeight,
  });

  /// Flutter weight used to choose this face.
  final FontWeight fontWeight;

  /// Flutter style used to choose this face.
  ///
  /// Catalog `oblique` faces are exposed as [FontStyle.italic].
  final FontStyle fontStyle;

  /// Catalog face id, such as `normal-400` or `italic-700`.
  final String faceId;

  /// Google Fonts-style filename stem, such as `Regular` or `BoldItalic`.
  final String filenamePart;

  /// Desktop and mobile file. Usually a TrueType or OpenType font.
  final NidefFontFile file;

  /// Web file when the catalog publishes a separate WOFF2.
  final NidefFontFile? webFile;

  /// Variable-font `wght` position, when this face is a named instance.
  final int? variationWeight;
}

/// One family in the pinned nidef.et catalog.
class NidefFontFamily {
  /// Creates a family description.
  const NidefFontFamily({
    required this.name,
    required this.slug,
    required this.sdkName,
    required this.category,
    required this.description,
    required this.attribution,
    required this.designers,
    required this.embeddingAllowed,
    required this.license,
    required this.faces,
  });

  /// Display name, such as `Abyssinica SIL`.
  final String name;

  /// Catalog slug, such as `abyssinica-sil`.
  final String slug;

  /// SDK identifier, such as `AbyssinicaSILFont`.
  final String sdkName;

  /// Catalog category, such as `serif` or `display`.
  final String category;

  /// Catalog description. May be empty.
  final String description;

  /// Short attribution line. May be empty.
  final String attribution;

  /// Designers named by the catalog.
  final List<String> designers;

  /// Whether the catalog marks the family as embeddable.
  final bool embeddingAllowed;

  /// License or notice published with the family.
  final NidefFontLicense license;

  /// Faces that can be selected with [FontWeight] and [FontStyle].
  final List<NidefFontFace> faces;

  /// Page for this family on nidef.et.
  String get url => 'https://nidef.et/fonts/$slug';
}
