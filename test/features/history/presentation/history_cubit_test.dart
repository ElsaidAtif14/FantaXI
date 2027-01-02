import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/history/data/models/manager_history_model.dart';
import 'package:fantasy/features/history/domain/repositories/history_repository.dart';
import 'package:fantasy/features/history/presentation/cubit/history_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HistoryCubit', () {
    test('starts in the initial state', () {
      final cubit = HistoryCubit(_FakeHistoryRepository());
      addTearDown(cubit.close);

      expect(cubit.state, isA<HistoryInitial>());
    });

    for (final entryId in [0, -2]) {
      test('rejects invalid manager id $entryId and retry is a no-op', () async {
        final repository = _FakeHistoryRepository();
        final cubit = HistoryCubit(repository);
        addTearDown(cubit.close);

        await cubit.loadHistory(entryId);
        expect(cubit.state, HistoryError('Invalid manager ID.'));
        expect(repository.calls, isEmpty);

        await cubit.retry();
        expect(repository.calls, isEmpty);
        expect(cubit.state, HistoryError('Invalid manager ID.'));
      });
    }

    test('emits loading then loaded history', () async {
      final repository = _FakeHistoryRepository();
      final gate = Completer<Either<Failure, ManagerHistoryModel>>();
      repository.enqueue((_) => gate.future);
      final cubit = HistoryCubit(repository);
      addTearDown(cubit.close);

      final future = cubit.loadHistory(42);
      expect(cubit.state, isA<HistoryLoading>());
      expect(repository.calls, [42]);

      final history = ManagerHistoryModel.dummy();
      gate.complete(Right(history));
      await future;

      final state = cubit.state as HistoryLoaded;
      expect(state.history, same(history));
    });

    test('emits error on failure and retry reloads the last valid id', () async {
      final repository = _FakeHistoryRepository();
      repository.enqueueImmediate(Left(Failure(errMessage: 'History down')));
      final cubit = HistoryCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadHistory(77);
      expect(cubit.state, HistoryError('History down'));

      final history = ManagerHistoryModel.dummy();
      repository.enqueueImmediate(Right(history));
      await cubit.retry();

      expect(repository.calls, [77, 77]);
      expect((cubit.state as HistoryLoaded).history, same(history));
    });

    test('retry without a previous valid id does nothing', () async {
      final repository = _FakeHistoryRepository();
      final cubit = HistoryCubit(repository);
      addTearDown(cubit.close);

      await cubit.retry();

      expect(repository.calls, isEmpty);
      expect(cubit.state, isA<HistoryInitial>());
    });

    test('ignores a stale response after a newer load starts', () async {
      final repository = _FakeHistoryRepository();
      final firstGate = Completer<Either<Failure, ManagerHistoryModel>>();
      repository.enqueue((_) => firstGate.future);
      final firstHistory = ManagerHistoryModel.dummy();
      final secondHistory = ManagerHistoryModel.dummy();
      final cubit = HistoryCubit(repository);
      addTearDown(cubit.close);

      final first = cubit.loadHistory(1);
      repository.enqueueImmediate(Right(secondHistory));
      final second = cubit.loadHistory(2);
      await second;
      expect((cubit.state as HistoryLoaded).history, same(secondHistory));

      firstGate.complete(Right(firstHistory));
      await first;

      final state = cubit.state as HistoryLoaded;
      expect(state.history, same(secondHistory));
      expect(repository.calls, [1, 2]);
    });

    test('an invalid load does not clear a stored manager id', () async {
      final repository = _FakeHistoryRepository();
      final history = ManagerHistoryModel.dummy();
      repository.enqueueImmediate(Right(history));
      final cubit = HistoryCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadHistory(42);
      await cubit.loadHistory(0);
      expect(cubit.state, HistoryError('Invalid manager ID.'));

      repository.enqueueImmediate(Right(history));
      await cubit.retry();

      expect(repository.calls, [42, 42]);
      expect(cubit.state, isA<HistoryLoaded>());
    });

    test('a response completing after close is ignored', () async {
      final repository = _FakeHistoryRepository();
      final gate = Completer<Either<Failure, ManagerHistoryModel>>();
      repository.enqueue((_) => gate.future);
      final cubit = HistoryCubit(repository);

      final pending = cubit.loadHistory(42);
      await cubit.close();
      gate.complete(Right(ManagerHistoryModel.dummy()));

      await expectLater(pending, completes);
    });
  });
}

typedef _HistoryHandler =
    Future<Either<Failure, ManagerHistoryModel>> Function(int entryId);

class _FakeHistoryRepository implements HistoryRepository {
  final List<int> calls = [];
  final List<_HistoryHandler> _handlers = [];

  void enqueue(_HistoryHandler handler) {
    _handlers.add(handler);
  }

  void enqueueImmediate(Either<Failure, ManagerHistoryModel> result) {
    _handlers.add((_) async => result);
  }

  @override
  Future<Either<Failure, ManagerHistoryModel>> getHistory(int entryId) {
    calls.add(entryId);
    if (_handlers.isEmpty) {
      throw StateError('Unexpected history request for $entryId');
    }
    return _handlers.removeAt(0)(entryId);
  }
}
