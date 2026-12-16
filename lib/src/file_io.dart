import 'dart:typed_data' show ByteData;

/// Whether the current platform is macOS.
bool get isMacOS => false;

/// Whether the current platform is Android.
bool get isAndroid => false;

/// Whether the code is running in a Flutter test.
bool get isTest => false;

/// Stub used on the web, where the app cannot write a font cache.
Future<void> saveFontToDeviceFileSystem({
  required String name,
  required String fileHash,
  required String extension,
  required List<int> bytes,
}) {
  return Future<void>.value();
}

/// Stub used on the web. There is no on-device font cache.
Future<ByteData?> loadFontFromDeviceFileSystem({
  required String name,
  required String fileHash,
  required String extension,
}) {
  return Future<ByteData?>.value();
}
