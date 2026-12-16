import 'package:material_ui/material_ui.dart';
import 'package:nidef_fonts/nidef_fonts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  NidefFonts.registerLicenses();
  final featured = <TextStyle>[
    NidefFonts.abyssinicaSIL(fontSize: 28),
    NidefFonts.adwa(fontSize: 28),
    NidefFonts.menbere(fontSize: 28, fontWeight: FontWeight.w600),
    NidefFonts.getFont('Ethiopic LeTewahedo', fontSize: 28),
  ];
  final ready = NidefFonts.pendingFonts(featured);
  runApp(NidefFontsDemo(ready: ready, styles: featured));
}

class NidefFontsDemo extends StatelessWidget {
  const NidefFontsDemo({required this.ready, required this.styles, super.key});

  final Future<List<void>> ready;
  final List<TextStyle> styles;

  @override
  Widget build(BuildContext context) {
    const sample = 'ሰላም ኢትዮጵያ፣ እንዴት አደርሽሁ።';
    return MaterialApp(
      title: 'nidef_fonts',
      home: Scaffold(
        appBar: AppBar(title: const Text('nidef.et fonts')),
        body: FutureBuilder<List<void>>(
          future: ready,
          builder: (BuildContext context, AsyncSnapshot<List<void>> snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Could not load fonts.\n${snapshot.error}'));
            }
            return ListView(
              padding: const EdgeInsets.all(24),
              children: <Widget>[
                for (final style in styles)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: Text(sample, style: style),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
