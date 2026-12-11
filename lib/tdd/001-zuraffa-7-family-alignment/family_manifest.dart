/// Shared helpers for the `001-zuraffa-7-family-alignment` behaviors: the
/// family manifest is read straight from the repository's own pubspecs, so
/// the scenarios assert the shipped state instead of a hand-kept copy of it.
library;

import 'dart:io';

import 'package:pub_semver/pub_semver.dart';

/// The five members of the `zuraffa_ffi` family, in publish order.
const List<String> familyPackages = <String>[
  'zuraffa_ffi',
  'zuraffa_ffi_platform',
  'zuraffa_ffi_android',
  'zuraffa_ffi_ios',
  'zuraffa_ffi_macos',
];

/// The repository root: the directory that holds the `packages/` folder.
Directory repositoryRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    if (Directory('${dir.path}/packages/zuraffa_ffi').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError(
    'Cannot locate the repository root from ${Directory.current.path}.',
  );
}

/// The raw text of a family member's pubspec.
String memberPubspec(String packageName) {
  final file = File(
    '${repositoryRoot().path}/packages/$packageName/pubspec.yaml',
  );
  if (!file.existsSync()) {
    throw StateError('Missing pubspec for $packageName.');
  }
  return file.readAsStringSync();
}

/// The constraint a family member declares for [dependency] (e.g. `zuraffa`).
String declaredConstraint(String packageName, String dependency) {
  final pattern = RegExp('^\\s*$dependency:\\s*(\\S+)\\s*\$', multiLine: true);
  final match = pattern.firstMatch(memberPubspec(packageName));
  if (match == null) {
    throw StateError(
      '$packageName declares no `$dependency` dependency.',
    );
  }
  return match.group(1)!;
}

/// The version a family member ships at. Under the mono-version policy the
/// whole family (and the core it targets) shares one version, so any
/// member's own version is the `zuraffa` release the family's constraint
/// must admit.
String declaredVersion(String packageName) {
  final match = RegExp(
    '^version:\\s*(\\S+)',
    multiLine: true,
  ).firstMatch(memberPubspec(packageName));
  if (match == null) {
    throw StateError('$packageName declares no version.');
  }
  return match.group(1)!;
}

/// Whether a caret constraint (e.g. `^8.0.0-dev.23`) admits [version].
///
/// Admission follows pub's own resolver semantics, pre-release ordering
/// included: `^8.0.0` does not admit `8.0.0-dev.23`, and `^8.0.0-dev.23` does
/// not admit `8.0.0-dev.1`.
bool constraintAdmits(String constraint, String version) {
  if (!constraint.startsWith('^')) {
    throw StateError('Unsupported constraint form: $constraint');
  }
  return VersionConstraint.parse(constraint).allows(Version.parse(version));
}
