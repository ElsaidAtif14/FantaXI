import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/bootstrap/domain/repositories/bootstrap_repository.dart';
import 'package:fantasy/features/bootstrap/presentation/cubit/bootstrap_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BootstrapCubit', () {
    test('starts in the initial state', () {
      final cubit = BootstrapCubit(_FakeBootstrapRepository());
      addTearDown(cubit.close);

      expect(cubit.state, isA<BootstrapInitial>());
    });

    test('emits loading then loaded and forwards refresh', () async {
      final repository = _FakeBootstrapRepository();
      final gate = Completer<Either<Failure, BootstrapModel>>();
      repository.enqueue((_) => gate.future);
      final cubit = BootstrapCubit(repository);
      addTearDown(cubit.close);

      final first = cubit.loadBootstrap();
      expect(cubit.state, isA<BootstrapLoading>());
      expect(repository.refreshCalls, [false]);

      final model = BootstrapModel.dummy();
      gate.complete(Right(model));
      await first;
      expect((cubit.state as BootstrapLoaded).data, same(model));

      final refreshGate = Completer<Either<Failure, BootstrapModel>>();
      repository.enqueue((_) => refreshGate.future);
      final refreshed = BootstrapModel.dummy();
      final second = cubit.loadBootstrap(refresh: true);
      expect(cubit.state, isA<BootstrapLoading>());
      expect(repository.refreshCalls, [false, true]);

      refreshGate.complete(Right(refreshed));
      await second;
      expect((cubit.state as BootstrapLoaded).data, same(refreshed));
    });

    test('emits the failure message on error', () async {
      final repository = _FakeBootstrapRepository();
      repository.enqueueImmediate(Left(Failure(errMessage: 'Bootstrap down')));
      final cubit = BootstrapCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadBootstrap();

      expect(cubit.state, BootstrapError('Bootstrap down'));
    });

    test('ignores a stale response after a newer load starts', () async {
      final repository = _FakeBootstrapRepository();
      final firstGate = Completer<Either<Failure, BootstrapModel>>();
      repository.enqueue((_) => firstGate.future);
      final first = BootstrapModel.dummy();
      final second = BootstrapModel.dummy();
      final cubit = BootstrapCubit(repository);
      addTearDown(cubit.close);

      final firstFuture = cubit.loadBootstrap();
      repository.enqueueImmediate(Right(second));
      final secondFuture = cubit.loadBootstrap(refresh: true);
      await secondFuture;
      expect((cubit.state as BootstrapLoaded).data, same(second));

      firstGate.complete(Right(first));
      await firstFuture;

      final state = cubit.state as BootstrapLoaded;
      expect(state.data, same(second));
      expect(repository.refreshCalls, [false, true]);
    });

    test('a response completing after close is ignored', () async {
      final repository = _FakeBootstrapRepository();
      final gate = Completer<Either<Failure, BootstrapModel>>();
      repository.enqueue((_) => gate.future);
      final cubit = BootstrapCubit(repository);

      final pending = cubit.loadBootstrap();
      await cubit.close();
      gate.complete(Right(BootstrapModel.dummy()));

      await expectLater(pending, completes);
    });
  });
}

typedef _BootstrapHandler =
    Future<Either<Failure, BootstrapModel>> Function(bool refresh);

class _FakeBootstrapRepository implements BootstrapRepository {
  final List<bool> refreshCalls = [];
  final List<_BootstrapHandler> _handlers = [];

  void enqueue(_BootstrapHandler handler) {
    _handlers.add(handler);
  }

  void enqueueImmediate(Either<Failure, BootstrapModel> result) {
    _handlers.add((_) async => result);
  }

  @override
  Future<Either<Failure, BootstrapModel>> getBootstrap({
    bool refresh = false,
  }) {
    refreshCalls.add(refresh);
    if (_handlers.isEmpty) {
      throw StateError('Unexpected bootstrap request');
    }
    return _handlers.removeAt(0)(refresh);
  }
}
