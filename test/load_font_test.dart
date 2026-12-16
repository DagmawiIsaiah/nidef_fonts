import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nidef_fonts/nidef_fonts.dart';
import 'package:nidef_fonts/src/nidef_fonts_base.dart';

void main() {
  late http.Client client;

  setUp(() {
    client = HttpOverrides.runZoned(
      () => IOClient(HttpClient()),
      createHttpClient: (SecurityContext? context) =>
          _DirectHttpOverrides().createHttpClient(context),
    );
    NidefFonts.config
      ..allowRuntimeFetching = true
      ..httpClient = client;
    resetNidefFontsStateForTest();
  });

  tearDown(() {
    client.close();
    NidefFonts.config
      ..allowRuntimeFetching = true
      ..httpClient = null;
    resetNidefFontsStateForTest();
  });

  test('downloads Adwa and verifies the catalog hash', () async {
    final style = NidefFonts.adwa(fontSize: 24);
    await NidefFonts.pendingFonts(<TextStyle>[style]);
    expect(style.fontFamily, 'Adwa_regular');
    expect(style.fontSize, 24);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('draws Ethiopic text with a Nidef style',
      (WidgetTester tester) async {
    late TextStyle style;
    await tester.runAsync(() async {
      style = NidefFonts.nyala(fontSize: 28);
      await NidefFonts.pendingFonts(<TextStyle>[style]);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Text('ሰላም ኢትዮጵያ', style: style)),
      ),
    );
    expect(find.text('ሰላም ኢትዮጵያ'), findsOneWidget);
    expect(tester.widget<Text>(find.text('ሰላም ኢትዮጵያ')).style?.fontFamily,
        'Nyala_regular');
  }, timeout: const Timeout(Duration(minutes: 2)));
}

/// Uses the real dart:io client. Flutter tests replace [HttpClient] with a fake
/// that answers every request with HTTP 400.
class _DirectHttpOverrides extends HttpOverrides {
  @override
  // The base implementation builds a real client. Calling it here skips the
  // fake client installed by flutter_test.
  // ignore: unnecessary_overrides
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context);
  }
}
