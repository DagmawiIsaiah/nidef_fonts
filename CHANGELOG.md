## 0.1.1

- Point the package repository at https://github.com/Suba-Labs-PLC/nidef_fonts.

## 0.1.0

- Initial release.
- Pins a nidef.et catalog release and exposes each family as a `NidefFonts` method.
- Downloads font files at runtime, checks the catalog SHA-256 and byte length, and caches accepted files on device.
- Prefers matching font files bundled in the app's assets.
- Includes license notices from the catalog and `NidefFonts.registerLicenses()`.
