import 'dart:async';

/// Exception thrown when a distributed lock could not be acquired within timeout.
class DistributedLockException implements Exception {
  const DistributedLockException(this.message);
  final String message;

  @override
  String toString() => 'DistributedLockException: $message';
}

/// Abstract contract for distributed locking across multi-instance production clusters.
abstract interface class DistributedLockProvider {
  /// Attempts to acquire a distributed lock for [resource] with a lease [ttl].
  /// Returns a fencing token or ownership string if successful, or `null` if locked.
  Future<String?> acquire(
    String resource, {
    Duration ttl = const Duration(seconds: 10),
  });

  /// Releases the lock if [lockToken] matches current ownership.
  Future<bool> release(String resource, String lockToken);
}

/// Prevents cache stampedes (thundering herds) by coalescing concurrent
/// invocations for the same key into a single asynchronous operation.
class SingleFlightCoordinator {
  SingleFlightCoordinator({
    this.distributedLock,
    this.lockRetryCount = 5,
    this.lockRetryDelay = const Duration(milliseconds: 50),
    this.lockTtl = const Duration(seconds: 10),
  }) {
    if (lockRetryCount < 1) {
      throw ArgumentError.value(
        lockRetryCount,
        'lockRetryCount',
        'Must be at least 1.',
      );
    }
    if (lockTtl <= Duration.zero) {
      throw ArgumentError.value(
        lockTtl,
        'lockTtl',
        'Must be greater than Duration.zero.',
      );
    }
  }

  final DistributedLockProvider? distributedLock;
  final int lockRetryCount;
  final Duration lockRetryDelay;
  final Duration lockTtl;
  final Map<String, Future<dynamic>> _inFlight = {};

  /// Executes [action] or joins an existing in-flight future for [key].
  Future<T> run<T>(String key, Future<T> Function() action) async {
    final existing = _inFlight[key];
    if (existing != null) {
      return (await existing) as T;
    }

    final completer = Completer<T>();
    completer.future.ignore();
    _inFlight[key] = completer.future;

    try {
      final result = await _executeWithLock(key, action);
      completer.complete(result);
      return result;
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<T> _executeWithLock<T>(String key, Future<T> Function() action) async {
    if (distributedLock == null) {
      return await action();
    }

    String? token;
    final lockResource = 'lock:$key';
    for (var i = 0; i < lockRetryCount; i++) {
      token = await distributedLock!.acquire(lockResource, ttl: lockTtl);
      if (token != null) break;
      if (i + 1 < lockRetryCount && lockRetryDelay > Duration.zero) {
        await Future<void>.delayed(lockRetryDelay);
      }
    }

    if (token == null) {
      throw DistributedLockException(
        'Failed to acquire distributed lock for resource: $lockResource',
      );
    }

    try {
      return await action();
    } finally {
      try {
        await distributedLock!.release(lockResource, token);
      } catch (_) {
        // Best-effort release; lease TTL bounds lock lifetime if release fails.
      }
    }
  }
}
