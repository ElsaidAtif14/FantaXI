import 'package:fantasy/core/constants/app_constants.dart';
import 'package:fantasy/core/di/injection.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/widgets/home_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final HomeCubit _cubit;
  late final Future<int> _entryIdFuture;
  bool _loadStarted = false;
  bool? _lastRouteActive;

  @override
  void initState() {
    super.initState();
    _cubit = sl<HomeCubit>();
    WidgetsBinding.instance.addObserver(this);
    _entryIdFuture = SharedPreferences.getInstance().then(
      (prefs) => prefs.getInt(AppConstants.entryIdKey) ?? 0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (_lastRouteActive == isCurrent) return;
    _lastRouteActive = isCurrent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cubit.setRouteActive(isCurrent);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _cubit.setAppActive(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: FutureBuilder<int>(
        future: _entryIdFuture,
        builder: (context, snap) {
          if (snap.hasData && snap.data! > 0 && !_loadStarted) {
            _loadStarted = true;
            final entryId = snap.data!;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _cubit.load(entryId);
            });
          }
          return HomeBody(
            managerId: snap.data,
            isEntryIdLoading: snap.connectionState != ConnectionState.done,
            entryIdError: snap.hasError ? snap.error.toString() : null,
          );
        },
      ),
    );
  }
}
