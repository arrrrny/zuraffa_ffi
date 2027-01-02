/// zuraffa_ffi — Ffi support for the Zuraffa ecosystem.
///
/// A pure-Dart port (`FfiPort`), a facade (`FfiService`),
/// typed failures, and explicit DI registration. Platform adapters implement
/// the port over an injected platform channel — the shared envelope machinery
/// lives in `zuraffa_ffi_platform_interface`.
///
/// The port contract and the three platform adapters are reachable from
/// this one entry point, so depending on `zuraffa_ffi` alone is enough:
/// the adapters are re-exported here instead of being separate
/// dependencies the consumer has to add by hand.
library;

// The whole failure vocabulary is re-exported so a consumer can match the
// sealed `AppFailure` union without depending on `zuraffa_core` directly.
export 'package:zuraffa_core/zuraffa_core.dart'
    show
        AppFailure,
        BoundaryViolationFailure,
        CancelledFailure,
        CompositeAbortFailure,
        ConflictFailure,
        Err,
        InterruptedFailure,
        NetworkFailure,
        NotFoundFailure,
        Ok,
        PolicyDeniedFailure,
        RateLimitFailure,
        Result,
        StorageFailure,
        SyncCursorRejectedFailure,
        TimeoutFailure,
        UnauthenticatedFailure,
        UnexpectedFailure,
        ZfaContext,
        ZfaTypeRegistry;

export 'src/ffi_service.dart';
export 'src/zuraffa_ffi_module.dart';

export 'package:zuraffa_ffi_android/zuraffa_ffi_android.dart';
export 'package:zuraffa_ffi_ios/zuraffa_ffi_ios.dart';
export 'package:zuraffa_ffi_macos/zuraffa_ffi_macos.dart';
export 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart'
    show
        ChannelInvoke,
        FfiComputePool,
        FfiException,
        FfiF32,
        FfiF64,
        FfiI32,
        FfiI64,
        FfiLibrary,
        FfiModule,
        FfiNativeBuffer,
        FfiPluginModule,
        FfiPort,
        FfiRegistry,
        FfiValue,
        NativeFfiPort,
        PlatformErrorMapper,
        PlatformFfiEnvelope,
        PlatformFfiErrorTaxonomy,
        ffiPlatformPorts;
