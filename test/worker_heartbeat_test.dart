import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meta_mantle/meta_mantle_server.dart';

class _ControlledRenewQueue implements RegenerationQueue {
  _ControlledRenewQueue(this._inner, {this.onRenew, this.failRenew = false});

  final FileRegenerationQueue _inner;
  final Future<void> Function()? onRenew;
  final bool failRenew;
  int renewCallCount = 0;

  @override
  QueueCapabilities get capabilities => _inner.capabilities;

  @override
  Future<RegenerationJob?> claimNext({
    DateTime? now,
    Duration lease = const Duration(minutes: 2),
  }) => _inner.claimNext(now: now, lease: lease);

  @override
  Future<RegenerationJob> renewLease(
    String id, {
    required String leaseToken,
    Duration extension = const Duration(minutes: 2),
    DateTime? now,
  }) async {
    renewCallCount++;
    if (onRenew != null) {
      await onRenew!();
    }
    if (failRenew) {
      throw StateError('Simulated heartbeat renewal failure');
    }
    return _inner.renewLease(
      id,
      leaseToken: leaseToken,
      extension: extension,
      now: now,
    );
  }

  @override
  Future<RegenerationJob> complete(String id, {required String leaseToken}) =>
      _inner.complete(id, leaseToken: leaseToken);

  @override
  Future<RegenerationJob> fail(
    String id, {
    required String leaseToken,
    required String errorCode,
    DateTime? now,
  }) => _inner.fail(id, leaseToken: leaseToken, errorCode: errorCode, now: now);

  @override
  Future<RegenerationJob> enqueue({
    required String siteId,
    required String tenantId,
    required String path,
    required String routeId,
    required List<String> tags,
    required String idempotencyKey,
    String? sourceVersion,
    int maxAttempts = 5,
    DateTime? now,
  }) => _inner.enqueue(
    siteId: siteId,
    tenantId: tenantId,
    path: path,
    routeId: routeId,
    tags: tags,
    idempotencyKey: idempotencyKey,
    sourceVersion: sourceVersion,
    maxAttempts: maxAttempts,
    now: now,
  );

  @override
  Future<List<RegenerationJob>> enqueueAll(
    List<RegenerationJobRequest> requests, {
    DateTime? now,
  }) => _inner.enqueueAll(requests, now: now);

  @override
  Future<RegenerationJob> cancel(String id) => _inner.cancel(id);

  @override
  Future<List<RegenerationJob>> list() => _inner.list();

  @override
  Future<RegenerationJob?> getById(String id) => _inner.getById(id);

  @override
  Future<int> cleanupCompleted({Duration maxAge = const Duration(days: 7)}) =>
      _inner.cleanupCompleted(maxAge: maxAge);

  @override
  Future<QueueMetrics> metrics() => _inner.metrics();

  @override
  Future<QueueRecoveryReport> recover() => _inner.recover();

  @override
  Future<void> checkpoint() => _inner.checkpoint();
}

void main() {
  group('Worker Lease Renewal & Heartbeat Tests', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('mm-heartbeat-');
    });

    tearDown(() async {
      try {
        await temp.delete(recursive: true);
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        try {
          await temp.delete(recursive: true);
        } catch (_) {}
      }
    });

    test(
      'renewLease explicitly extends lease deadline on claimed job',
      () async {
        final queueDir = Directory('${temp.path}/queue');
        final queue = FileRegenerationQueue(queueDir);

        var currentTime = DateTime.utc(2026, 1, 1, 12, 0, 0);

        await queue.enqueue(
          siteId: 'site-1',
          tenantId: 'tenant-1',
          path: '/renew',
          routeId: 'pages',
          tags: const [],
          idempotencyKey: 'key-renew',
          now: currentTime,
        );

        // Claim job with 60 second lease
        final claimed = await queue.claimNext(
          now: currentTime,
          lease: const Duration(seconds: 60),
        );
        expect(claimed, isNotNull);
        expect(
          claimed!.leaseUntil,
          currentTime.add(const Duration(seconds: 60)),
        );

        // 40 seconds pass, renew lease for another 60 seconds
        currentTime = currentTime.add(const Duration(seconds: 40));
        final renewed = await queue.renewLease(
          claimed.id,
          leaseToken: claimed.leaseToken!,
          extension: const Duration(seconds: 60),
          now: currentTime,
        );

        expect(
          renewed.leaseUntil,
          currentTime.add(const Duration(seconds: 60)),
        );
        expect(renewed.leaseUntil!.isAfter(claimed.leaseUntil!), isTrue);
      },
    );

    test(
      'renewLease throws StateError if lease was reclaimed by another worker',
      () async {
        final queueDir = Directory('${temp.path}/queue');
        final queue = FileRegenerationQueue(queueDir);

        var currentTime = DateTime.utc(2026, 1, 1, 12, 0, 0);

        await queue.enqueue(
          siteId: 'site-1',
          tenantId: 'tenant-1',
          path: '/steal',
          routeId: 'pages',
          tags: const [],
          idempotencyKey: 'key-steal',
          now: currentTime,
        );

        // Worker 1 claims job
        final worker1Claim = await queue.claimNext(
          now: currentTime,
          lease: const Duration(seconds: 30),
        );
        expect(worker1Claim, isNotNull);

        // 35 seconds pass - lease expires!
        currentTime = currentTime.add(const Duration(seconds: 35));

        // Worker 2 claims the expired job
        final worker2Claim = await queue.claimNext(
          now: currentTime,
          lease: const Duration(seconds: 30),
        );
        expect(worker2Claim, isNotNull);
        expect(worker2Claim!.id, worker1Claim!.id);
        expect(worker2Claim.leaseToken, isNot(worker1Claim.leaseToken));

        // Worker 1 tries to renew its stale lease -> must be rejected
        expect(
          () => queue.renewLease(
            worker1Claim.id,
            leaseToken: worker1Claim.leaseToken!,
            extension: const Duration(seconds: 30),
            now: currentTime,
          ),
          throwsStateError,
        );
      },
    );

    test('RegenerationWorker heartbeat periodically renews lease during long job', () async {
      final queueDir = Directory('${temp.path}/queue');
      final queue = FileRegenerationQueue(queueDir);

      await queue.enqueue(
        siteId: 'site-1',
        tenantId: 'tenant-1',
        path: '/long',
        routeId: 'pages',
        tags: const [],
        idempotencyKey: 'key-long',
      );

      var heartbeatCount = 0;
      final worker = RegenerationWorker(
        queue: queue,
        // Short lease of 300ms, heartbeat interval of 80ms
        leaseDuration: const Duration(milliseconds: 300),
        heartbeatInterval: const Duration(milliseconds: 80),
        handle: (job) async {
          // Simulate handler taking 500ms (longer than the initial 300ms lease)
          for (var i = 0; i < 5; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            heartbeatCount++;
          }
        },
      );

      final result = await worker.processNext();
      expect(result, RegenerationWorkerResult.completed);
      expect(heartbeatCount, 5);

      // Verify job is completed in queue
      final next = await queue.claimNext();
      expect(next, isNull);
    });

    test('RegenerationWorker returns leaseLost when heartbeat fails due to lease theft', () async {
      final queueDir = Directory('${temp.path}/queue');
      final queue = FileRegenerationQueue(queueDir);

      var now = DateTime.utc(2026, 1, 1, 10, 0, 0);

      await queue.enqueue(
        siteId: 'site-1',
        tenantId: 'tenant-1',
        path: '/stolen',
        routeId: 'pages',
        tags: const [],
        idempotencyKey: 'key-stolen',
        now: now,
      );

      final worker = RegenerationWorker(
        queue: queue,
        leaseDuration: const Duration(milliseconds: 100),
        heartbeatInterval: const Duration(milliseconds: 40),
        clock: () => now,
        handle: (job) async {
          // Simulate sudden clock jump where another worker reclaims the lease
          now = now.add(const Duration(seconds: 10));
          // Steal the lease with another worker call
          await queue.claimNext(now: now, lease: const Duration(seconds: 60));
          // Wait for heartbeat to attempt renewal and fail
          await Future<void>.delayed(const Duration(milliseconds: 90));
        },
      );

      final result = await worker.processNext(now: now);
      expect(result, RegenerationWorkerResult.leaseLost);
    });

    test(
      'RegenerationWorker returns leaseLost when heartbeat renewal fails',
      () async {
        final queueDir = Directory('${temp.path}/queue');
        final baseQueue = FileRegenerationQueue(queueDir);
        final queue = _ControlledRenewQueue(baseQueue, failRenew: true);

        await queue.enqueue(
          siteId: 'site-1',
          tenantId: 'tenant-1',
          path: '/renew-fail',
          routeId: 'pages',
          tags: const [],
          idempotencyKey: 'key-renew-fail',
        );

        final worker = RegenerationWorker(
          queue: queue,
          leaseDuration: const Duration(milliseconds: 200),
          heartbeatInterval: const Duration(milliseconds: 20),
          handle: (job) async {
            await Future<void>.delayed(const Duration(milliseconds: 80));
          },
        );

        final result = await worker.processNext();
        expect(result, RegenerationWorkerResult.leaseLost);
        expect(queue.renewCallCount, greaterThanOrEqualTo(1));
      },
    );

    test('RegenerationWorker drains in-flight heartbeat before completion without false leaseLost and stops timer', () async {
      final queueDir = Directory('${temp.path}/queue');
      final baseQueue = FileRegenerationQueue(queueDir);
      final renewStarted = Completer<void>();
      final allowRenewToFinish = Completer<void>();

      final queue = _ControlledRenewQueue(
        baseQueue,
        onRenew: () async {
          if (!renewStarted.isCompleted) {
            renewStarted.complete();
          }
          await allowRenewToFinish.future;
        },
      );

      await queue.enqueue(
        siteId: 'site-1',
        tenantId: 'tenant-1',
        path: '/completion-race',
        routeId: 'pages',
        tags: const [],
        idempotencyKey: 'key-race',
      );

      final worker = RegenerationWorker(
        queue: queue,
        leaseDuration: const Duration(milliseconds: 500),
        heartbeatInterval: const Duration(milliseconds: 15),
        handle: (job) async {
          // Wait until a heartbeat renewal is actively in-flight, then finish handler immediately.
          await renewStarted.future;
          // Release the in-flight renewal shortly after handler completes.
          Future<void>.delayed(const Duration(milliseconds: 30), () {
            if (!allowRenewToFinish.isCompleted) {
              allowRenewToFinish.complete();
            }
          });
        },
      );

      final result = await worker.processNext();
      expect(result, RegenerationWorkerResult.completed);
      final countAtCompletion = queue.renewCallCount;
      expect(countAtCompletion, equals(1));

      // Verify heartbeat timer was cancelled and does not fire again after completion
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(queue.renewCallCount, equals(countAtCompletion));
    });
  });
}
