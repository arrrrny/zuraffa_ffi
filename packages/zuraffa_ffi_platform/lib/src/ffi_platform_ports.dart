import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_port.dart';
import 'native_ffi_port.dart';

/// The process-wide [FfiPort] slot (zuraffa_core#362).
///
/// It is the kernel's typed, test-resettable replacement for a hand-rolled
/// mutable global: [ZfaPlatformPortRegistry.port] creates the in-process
/// [NativeFfiPort] on first read and caches it, an OS adapter (or a fake) is
/// swapped in with [ZfaPlatformPortRegistry.register], and
/// [ZfaPlatformPortRegistry.resetForTesting] releases it so the next test
/// starts from a fresh port.
final ZfaPlatformPortRegistry<FfiPort> ffiPlatformPorts =
    ZfaPlatformPortRegistry<FfiPort>(NativeFfiPort.new);
