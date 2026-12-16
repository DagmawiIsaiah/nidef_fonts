import 'package:flutter/foundation.dart';

import 'generated/nidef_font_catalog.g.dart';
import 'nidef_font_family.dart';

export 'generated/nidef_font_catalog.g.dart'
    show kNidefCatalogGeneration, kNidefCatalogReleaseId;

final Map<String, NidefFontFamily> _byKey = <String, NidefFontFamily>{};

/// Every family in the pinned catalog, sorted by name.
List<NidefFontFamily> get nidefFontFamilies {
  _ensureIndex();
  final families = _byKey.values.toSet().toList()
    ..sort((NidefFontFamily a, NidefFontFamily b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return List<NidefFontFamily>.unmodifiable(families);
}

/// Looks up a family by display name, slug, SDK name, or method name.
///
/// Matching ignores case and surrounding whitespace.
NidefFontFamily? lookupNidefFontFamily(String name) {
  _ensureIndex();
  return _byKey[name.trim().toLowerCase()];
}

/// Registers every family's license text with [LicenseRegistry].
///
/// Safe to call more than once. Later calls do nothing.
void registerNidefFontLicenses() {
  if (_licensesRegistered) {
    return;
  }
  _licensesRegistered = true;
  LicenseRegistry.addLicense(() async* {
    for (final family in nidefFontFamilies) {
      yield LicenseEntryWithLineBreaks(
          <String>[family.name], family.license.text);
    }
  });
}

var _indexReady = false;
var _licensesRegistered = false;

String? _methodLookupKey(String sdkName) {
  final identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  if (sdkName.endsWith('Font') && sdkName.length > 4) {
    final raw = sdkName.substring(0, sdkName.length - 4);
    final method = raw[0].toLowerCase() + raw.substring(1);
    if (identifier.hasMatch(method)) {
      return method.toLowerCase();
    }
  }
  if (sdkName.isEmpty) {
    return null;
  }
  final direct = sdkName[0].toLowerCase() + sdkName.substring(1);
  if (identifier.hasMatch(direct)) {
    return direct.toLowerCase();
  }
  return null;
}

void _ensureIndex() {
  if (_indexReady) {
    return;
  }
  for (final family in kNidefFontFamilies) {
    _byKey.putIfAbsent(family.name.toLowerCase(), () => family);
    _byKey.putIfAbsent(family.slug.toLowerCase(), () => family);
    _byKey.putIfAbsent(family.sdkName.toLowerCase(), () => family);
    final method = _methodLookupKey(family.sdkName);
    if (method != null) {
      _byKey.putIfAbsent(method, () => family);
    }
  }
  _indexReady = true;
}
