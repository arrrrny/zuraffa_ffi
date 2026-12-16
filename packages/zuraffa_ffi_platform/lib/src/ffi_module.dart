/// A native library bound to [id] inside the owning port until unloaded.
class FfiModule {
  final String id;

  /// The size of the loaded image when the platform reports one; a native
  /// library binding reports `0`.
  final int byteLength;

  const FfiModule({required this.id, this.byteLength = 0});
}
