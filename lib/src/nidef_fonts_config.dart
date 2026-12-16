import 'package:http/http.dart' as http;

/// Behavior knobs shared by the full and lite font APIs.
class NidefFontsConfig {
  /// Whether the package may download font files from nidef.et.
  ///
  /// Set this to false when every font file you use is bundled as an asset.
  bool allowRuntimeFetching = true;

  /// Client used to download font files.
  ///
  /// When this is null, the package uses a shared [http.Client].
  /// If you supply a client, you are responsible for closing it.
  http.Client? httpClient;
}

/// Shared configuration used by both entry points.
final NidefFontsConfig sharedNidefFontsConfig = NidefFontsConfig();
