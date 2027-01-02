import 'dart:async';

import 'package:fantasy/core/network/successful_request_cache.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SuccessfulRequestCache edge cases', () {
    test('treats exact TTL boundary as expired and removes cached value', () async {
      var now = DateTime(2026, 1, 1, 12);
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
        clock: () => now,
      );
      var requests = 0;
      expect(await cache.get('key', () async => ++requests), 1);
      expect(cache.cachedCount, 1);

      now = now.add(const Duration(minutes: 5));
      final gate = Completer<int>();
      Future<int> load() {
        requests++;
        return gate.future;
      }

      final pending = cache.get('key', load);
      expect(requests, 2);
      expect(cache.cachedCount, 0);
      expect(cache.inFlightCount, 1);

      gate.complete(2);
      expect(await pending, 2);
      expect(cache.cachedCount, 1);
      expect(cache.inFlightCount, 0);
    });

    test('refresh resets expiry from the refreshed request clock', () async {
      var now = DateTime(2026, 1, 1, 12);
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
        clock: () => now,
      );
      var requests = 0;

      expect(await cache.get('key', () async => ++requests), 1);
      now = now.add(const Duration(minutes: 4));
      expect(
        await cache.get('key', () async => ++requests, refresh: true),
        2,
      );

      now = now.add(const Duration(minutes: 4));
      expect(await cache.get('key', () async => ++requests), 2);
      expect(requests, 2);

      now = now.add(const Duration(minutes: 1));
      expect(await cache.get('key', () async => ++requests), 3);
      expect(requests, 3);
    });

    test('global invalidation clears in-flight work and ignores stale results', () async {
      var now = DateTime(2026, 1, 1, 12);
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
        clock: () => now,
      );
      final staleGate = Completer<int>();
      var staleRequests = 0;

      final stale = cache.get('a', () {
        staleRequests++;
        return staleGate.future;
      });
      expect(cache.inFlightCount, 1);
      expect(staleRequests, 1);

      cache.invalidate();
      expect(cache.inFlightCount, 0);
      expect(cache.cachedCount, 0);

      var replacementRequests = 0;
      expect(
        await cache.get('a', () async => ++replacementRequests + 10),
        11,
      );
      expect(cache.cachedCount, 1);

      staleGate.complete(1);
      expect(await stale, 1);
      expect(cache.cachedCount, 1);
      expect(await cache.get('a', () async => 99), 11);
      expect(replacementRequests, 1);
    });

    test('key invalidation keeps other keys and ignores stale results', () async {
      final now = DateTime(2026, 1, 1, 12);
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
        clock: () => now,
      );
      var otherRequests = 0;
      expect(
        await cache.get('other', () async => ++otherRequests + 99),
        100,
      );

      final staleGate = Completer<int>();
      var staleRequests = 0;
      final stale = cache.get('a', () {
        staleRequests++;
        return staleGate.future;
      });
      expect(cache.inFlightCount, 1);

      cache.invalidate('a');
      expect(cache.inFlightCount, 0);
      expect(cache.cachedCount, 1);

      var replacementRequests = 0;
      expect(
        await cache.get('a', () async => ++replacementRequests + 10),
        11,
      );
      expect(cache.cachedCount, 2);

      staleGate.complete(1);
      expect(await stale, 1);
      expect(cache.cachedCount, 2);
      expect(await cache.get('a', () async => 999), 11);
      expect(await cache.get('other', () async => 999), 100);
      expect(staleRequests, 1);
      expect(replacementRequests, 1);
      expect(otherRequests, 1);
    });

    test('failed refresh preserves the previously cached value', () async {
      final now = DateTime(2026, 1, 1, 12);
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
        clock: () => now,
      );
      var requests = 0;
      Future<int> load() async {
        requests++;
        if (requests == 2) throw StateError('refresh failed');
        return requests;
      }

      expect(await cache.get('key', load), 1);
      await expectLater(
        cache.get('key', load, refresh: true),
        throwsStateError,
      );

      expect(cache.inFlightCount, 0);
      expect(cache.cachedCount, 1);
      expect(await cache.get('key', load), 1);
      expect(requests, 2);
    });

    test('synchronous throw is not cached and can be retried', () async {
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
      );
      var requests = 0;
      Future<int> load() {
        requests++;
        if (requests == 1) throw StateError('sync failure');
        return Future.value(7);
      }

      await expectLater(cache.get('key', load), throwsStateError);
      expect(requests, 1);
      expect(cache.inFlightCount, 0);
      expect(cache.cachedCount, 0);

      expect(await cache.get('key', load), 7);
      expect(requests, 2);
      expect(cache.cachedCount, 1);
    });

    test('concurrent waiters share failure and later retry succeeds', () async {
      final cache = SuccessfulRequestCache<String, int>(
        ttl: const Duration(minutes: 5),
      );
      final gate = Completer<int>();
      var requests = 0;
      Future<int> load() {
        requests++;
        return gate.future;
      }

      final first = cache.get('key', load);
      final second = cache.get('key', load);
      expect(requests, 1);
      expect(cache.inFlightCount, 1);

      gate.completeError(StateError('boom'));
      await expectLater(first, throwsStateError);
      await expectLater(second, throwsStateError);
      expect(cache.inFlightCount, 0);
      expect(cache.cachedCount, 0);

      expect(await cache.get('key', () async => ++requests), 2);
      expect(requests, 2);
    });
  });
}
