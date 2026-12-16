# nidef_fonts

A Flutter package to use fonts from [nidef.et](https://nidef.et/). The API follows [`google_fonts`](https://pub.dev/packages/google_fonts): request a `TextStyle` or `TextTheme` by family, and the package loads the file.

Nidef publishes Ethiopian and Ethiopic typefaces. This package pins one catalog release, downloaded from `https://nidef.et/api/v1/catalog`. Regenerate it with `dart run tool/update_catalog.dart`.

## Features

- HTTP fetching at runtime, which keeps font bytes out of the app download.
- A device cache of files whose length and SHA-256 match the catalog.
- Asset bundling. A matching file in your assets is used instead of the network.

## Usage

```dart
import 'package:nidef_fonts/nidef_fonts.dart';

Text(
  'ሰላም ኢትዮጵያ',
  style: NidefFonts.adwa(),
);
```

`getFont` accepts the display name, the catalog slug, or the SDK name:

```dart
Text('ሰላም', style: NidefFonts.getFont('Adwa', fontSize: 32));
Text('ሰላም', style: NidefFonts.getFont('adwa', fontWeight: FontWeight.w700));
```

Pass an existing style when you want to keep its color, size, or spacing:

```dart
Text(
  'ሰላም ኢትዮጵያ',
  style: NidefFonts.abyssinicaSIL(
    textStyle: Theme.of(context).textTheme.headlineMedium,
    fontWeight: FontWeight.w400,
  ),
);
```

Use a family for a whole text theme:

```dart
MaterialApp(
  theme: ThemeData(
    textTheme: NidefFonts.abyssinicaSILTextTheme(),
  ),
);
```

`NidefFonts.asMap()` lists every generated method by display name. `NidefFonts.families` and `NidefFonts.metadata('Adwa')` expose the catalog record, including designers and the license text.

### Smaller builds

`NidefFonts.adwa()` and the other generated methods live in `package:nidef_fonts/nidef_fonts.dart`. To avoid compiling those methods, import the lite library and look families up by name:

```dart
import 'package:nidef_fonts/nidef_fonts_lite.dart';

Text('ሰላም', style: NidefFontsLite.getFont('Adwa'));
```

The catalog data is still included. The lite library only drops the per-family method wrappers.

### Avoid a font swap

Creating a style starts the load. Wait for it before the first frame:

```dart
final style = NidefFonts.adwa(fontSize: 32);
await NidefFonts.pendingFonts(<TextStyle>[style]);
```

### Turn off network fetches

```dart
NidefFonts.config.allowRuntimeFetching = false;
```

Do this only after the font files you use are bundled as assets. macOS apps also need client network permission while fetching is enabled. See [Flutter networking platform notes](https://docs.flutter.dev/data-and-backend/networking#platform-notes).

## Bundling fonts

Put the files in any asset directory and list that directory in `pubspec.yaml`. Do not also declare them under `flutter.fonts`. The package matches these names, case-insensitively:

- `Adwa-Regular.ttf` (family name plus weight stem)
- `adwa/normal-400.ttf` (catalog slug plus face id)
- `adwa-normal-400.otf`

Weight stems follow the same names as `google_fonts`:

| Weight | Filename stem |
| --- | --- |
| w100 | Thin |
| w200 | ExtraLight |
| w300 | Light |
| w400 | Regular |
| w500 | Medium |
| w600 | SemiBold |
| w700 | Bold |
| w800 | ExtraBold |
| w900 | Black |

Italic faces append `Italic`, and regular italic is just `Italic`. Download the TrueType or OpenType file from the family page on nidef.et. On the web, a `.woff2` with the same stem is preferred when it is bundled.

Variable families such as Menbere are published as one file. Bundle it once under the catalog face id, for example `menbere/normal-400.ttf`. Each named instance also matches its own stem, such as `Menbere-Bold.ttf`, if you copy that same file.

## Licenses

Font files are not part of this package. Each family has its own notice, and many Nidef listings do not confirm redistribution or commercial use. `NidefFonts.metadata(name)!.license` includes the notice text, the catalog URL, and `redistributionConfirmed`.

Register the bundled notices with Flutter's license registry before `runApp`:

```dart
void main() {
  NidefFonts.registerLicenses();
  runApp(const MyApp());
}
```

Review each notice before you ship a family in a release build. When `redistributionConfirmed` is false, the package still loads the file, and it prints a reminder in debug mode.

## Updating the catalog

From the package root:

```sh
dart run tool/update_catalog.dart
```

The tool downloads the current release, checks the manifest and font-list checksums, checks each license file, and rewrites `lib/src/generated/`.
