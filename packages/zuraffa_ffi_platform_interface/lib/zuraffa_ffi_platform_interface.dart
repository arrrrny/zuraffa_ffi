/// Shared core for the `zuraffa_ffi` platform adapters: the transport
/// envelope plus the platform-neutral FFI contract (port, module, value,
/// typed failure) the adapters implement and the app-facing facade builds on.
library;

export 'src/ffi_compute_pool.dart';
export 'src/ffi_exception.dart';
export 'src/ffi_library.dart';
export 'src/ffi_module.dart';
export 'src/ffi_native_buffer.dart';
export 'src/ffi_platform_ports.dart';
export 'src/ffi_plugin_module.dart';
export 'src/ffi_port.dart';
export 'src/ffi_registry.dart';
export 'src/ffi_value.dart';
export 'src/native_ffi_port.dart';
export 'src/platform_ffi_envelope.dart';
export 'src/platform_ffi_taxonomy.dart';
