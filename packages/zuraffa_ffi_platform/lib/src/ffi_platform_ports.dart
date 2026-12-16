import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_port.dart';
import 'native_ffi_port.dart';

/// The opt-in process-wide [FfiPort] slot (zuraffa_core#362).
///
/// It is the kernel's typed, test-resettable replacement for a hand-rolled
/// mutable global: [ZfaPlatformPortRegistry.port] creates the in-process
/// [NativeFfiPort] on first read and caches it, an OS adapter (or a fake) is
/// swapped in with [ZfaPlatformPortRegistry.register], and
/// [ZfaPlatformPortRegistry.resetForTesting] releases it so the next test
/// starts from a fresh port.
///
/// Nothing reads this slot implicitly: `registerFfiDependencies` keeps its
/// deliberate `port_not_wired` placeholder (defaulting to [NativeFfiPort]
/// would silently claim support on every platform, since its
/// `isSupported` answers `true`), the platform registration helpers build
/// their own port, and `FfiPluginModule` requires an explicit port. A
/// consumer opts in by reading [ZfaPlatformPortRegistry.port] and passing it
/// to one of those entry points.
final ZfaPlatformPortRegistry<FfiPort> ffiPlatformPorts =
    ZfaPlatformPortRegistry<FfiPort>(NativeFfiPort.new);
