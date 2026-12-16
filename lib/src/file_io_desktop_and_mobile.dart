import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Whether the current platform is macOS.
bool get isMacOS => Platform.isMacOS;

/// Whether the current platform is Android.
bool get isAndroid => Platform.isAndroid;

/// Whether the code is running in a Flutter test.
bool get isTest => Platform.environment.containsKey('FLUTTER_TEST');

/// Writes [bytes] under the application support directory.
Future<void> saveFontToDeviceFileSystem({
  required String name,
  required String fileHash,
  required String extension,
  required List<int> bytes,
}) async {
  final file = await _localFile(name, fileHash, extension);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}

/// Reads a font previously stored by [saveFontToDeviceFileSystem].
Future<ByteData?> loadFontFromDeviceFileSystem({
  required String name,
  required String fileHash,
  required String extension,
}) async {
  try {
    final file = await _localFile(name, fileHash, extension);
    if (!file.existsSync()) {
      return null;
    }
    final contents = await file.readAsBytes();
    if (contents.isEmpty) {
      return null;
    }
    return ByteData.view(Uint8List.fromList(contents).buffer);
  } on Object {
    return null;
  }
}

Future<Directory> get _cacheDirectory async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}${Platform.pathSeparator}nidef_fonts');
}

Future<File> _localFile(String name, String fileHash, String extension) async {
  final directory = await _cacheDirectory;
  final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_');
  final safeExtension = extension.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '');
  return File(
      '${directory.path}${Platform.pathSeparator}${safeName}_$fileHash.$safeExtension');
}
