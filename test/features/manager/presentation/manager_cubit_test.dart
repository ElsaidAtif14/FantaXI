import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/manager/domain/repositories/manager_repository.dart';
import 'package:fantasy/features/manager/presentation/cubit/manager_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ManagerCubit', () {
    test('starts in the initial state', () {
      final cubit = ManagerCubit(_FakeManagerRepository());
      addTearDown(cubit.close);

      expect(cubit.state, isA<ManagerInitial>());
    });

    for (final entryId in [0, -5]) {
      test('rejects invalid manager id $entryId without requesting', () async {
        final repository = _FakeManagerRepository();
        final cubit = ManagerCubit(repository);
        addTearDown(cubit.close);

        await cubit.loadManager(entryId, refresh: true);

        expect(cubit.state, ManagerError('Invalid manager ID.'));
        expect(repository.calls, isEmpty);
      });
    }

    test('emits loading then loaded and forwards refresh', () async {
      final repository = _FakeManagerRepository();
      final firstGate = Completer<Either<Failure, FantasyManagerModel>>();
      repository.enqueue((_, _) => firstGate.future);
      final cubit = ManagerCubit(repository);
      addTearDown(cubit.close);

      final firstFuture = cubit.loadManager(42);
      expect(cubit.state, isA<ManagerLoading>());
      expect(repository.calls, [(entryId: 42, refresh: false)]);

      final first = _manager(42);
      firstGate.complete(Right(first));
      await firstFuture;
      expect((cubit.state as ManagerLoaded).manager, same(first));

      final refreshGate = Completer<Either<Failure, FantasyManagerModel>>();
      repository.enqueue((_, _) => refreshGate.future);
      final refreshFuture = cubit.loadManager(42, refresh: true);
      expect(cubit.state, isA<ManagerLoading>());
      expect(repository.calls, [
        (entryId: 42, refresh: false),
        (entryId: 42, refresh: true),
      ]);

      final refreshed = _manager(42);
      refreshGate.complete(Right(refreshed));
      await refreshFuture;
      expect((cubit.state as ManagerLoaded).manager, same(refreshed));
    });

    test('emits the failure message on error', () async {
      final repository = _FakeManagerRepository();
      repository.enqueueImmediate(Left(Failure(errMessage: 'Manager down')));
      final cubit = ManagerCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadManager(42);

      expect(cubit.state, ManagerError('Manager down'));
    });

    test('ignores a stale response after a newer load starts', () async {
      final repository = _FakeManagerRepository();
      final firstGate = Completer<Either<Failure, FantasyManagerModel>>();
      repository.enqueue((_, _) => firstGate.future);
      final first = _manager(1);
      final second = _manager(2);
      final cubit = ManagerCubit(repository);
      addTearDown(cubit.close);

      final firstFuture = cubit.loadManager(1);
      repository.enqueueImmediate(Right(second));
      final secondFuture = cubit.loadManager(2);
      await secondFuture;
      expect((cubit.state as ManagerLoaded).manager, same(second));

      firstGate.complete(Right(first));
      await firstFuture;

      final state = cubit.state as ManagerLoaded;
      expect(state.manager, same(second));
      expect(repository.calls, [
        (entryId: 1, refresh: false),
        (entryId: 2, refresh: false),
      ]);
    });

    test('a response completing after close is ignored', () async {
      final repository = _FakeManagerRepository();
      final gate = Completer<Either<Failure, FantasyManagerModel>>();
      repository.enqueue((_, _) => gate.future);
      final cubit = ManagerCubit(repository);

      final pending = cubit.loadManager(42);
      await cubit.close();
      gate.complete(Right(_manager(42)));

      await expectLater(pending, completes);
    });

    test('an invalid call does not cancel an in-flight load', () async {
      final repository = _FakeManagerRepository();
      final gate = Completer<Either<Failure, FantasyManagerModel>>();
      repository.enqueue((_, _) => gate.future);
      final manager = _manager(42);
      final cubit = ManagerCubit(repository);
      addTearDown(cubit.close);

      final pending = cubit.loadManager(42);
      await cubit.loadManager(0);
      expect(cubit.state, ManagerError('Invalid manager ID.'));

      gate.complete(Right(manager));
      await pending;

      // Characterization of current behavior: validation returns before the
      // generation counter is bumped, so the pending load still emits.
      expect((cubit.state as ManagerLoaded).manager, same(manager));
    });
  });
}

typedef _ManagerHandler =
    Future<Either<Failure, FantasyManagerModel>> Function(
      int entryId,
      bool refresh,
    );

class _FakeManagerRepository implements ManagerRepository {
  final List<({int entryId, bool refresh})> calls = [];
  final List<_ManagerHandler> _handlers = [];

  void enqueue(_ManagerHandler handler) {
    _handlers.add(handler);
  }

  void enqueueImmediate(Either<Failure, FantasyManagerModel> result) {
    _handlers.add((_, _) async => result);
  }

  @override
  Future<Either<Failure, FantasyManagerModel>> getManager(
    int entryId, {
    bool refresh = false,
  }) {
    calls.add((entryId: entryId, refresh: refresh));
    if (_handlers.isEmpty) {
      throw StateError('Unexpected manager request for $entryId');
    }
    return _handlers.removeAt(0)(entryId, refresh);
  }
}

FantasyManagerModel _manager(int id) {
  return FantasyManagerModel(
    id: id,
    teamName: 'Team $id',
    playerFirstName: 'First',
    playerLastName: 'Last',
    totalPoints: 100,
    overallRank: 1000,
    eventPoints: 50,
    currentEvent: 7,
    enteredEvents: const [1, 2, 3, 4, 5, 6, 7],
    bank: 1.5,
    teamValue: 100.5,
    classicLeagues: const [],
    globalLeagues: const [],
    cupMatches: const [],
  );
}
