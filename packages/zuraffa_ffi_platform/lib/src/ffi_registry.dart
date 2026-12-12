/// A minimal explicit service registry.
///
/// The v8 migration removes the global `GetIt` locator: a caller owns a
/// registry, passes it to the registration helpers, and resolves from the
/// same instance. It is intentionally small — the family's wiring is a
/// handful of ports and services, not a container framework.
final class FfiRegistry {
  final Map<Type, Object> _services = <Type, Object>{};

  /// Registers [service] under its static type.
  void register<T extends Object>(T service) {
    _services[T] = service;
  }

  /// Whether a service is registered under [T].
  bool isRegistered<T extends Object>() => _services.containsKey(T);

  /// The service registered under [T].
  ///
  /// Throws a [StateError] when nothing is registered: a missing registration
  /// is a wiring error, not a platform failure.
  T resolve<T extends Object>() {
    final service = _services[T];
    if (service == null) {
      throw StateError('No service registered for $T.');
    }
    return service as T;
  }

  /// Removes the service registered under [T], if any.
  void unregister<T extends Object>() {
    _services.remove(T);
  }

  /// Removes every registration.
  void reset() => _services.clear();
}
