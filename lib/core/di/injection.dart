import 'package:get_it/get_it.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:fantasy/features/manager/data/repositories/manager_repository_impl.dart';
import 'package:fantasy/features/manager/domain/repositories/manager_repository.dart';
import 'package:fantasy/features/manager/presentation/cubit/manager_cubit.dart';
import 'package:fantasy/features/league/data/repositories/league_repository_impl.dart';
import 'package:fantasy/features/league/domain/repositories/league_repository.dart';
import 'package:fantasy/features/league/presentation/cubit/league_cubit.dart';
import 'package:fantasy/features/history/data/repositories/history_repository_impl.dart';
import 'package:fantasy/features/history/domain/repositories/history_repository.dart';
import 'package:fantasy/features/history/presentation/cubit/history_cubit.dart';
import 'package:fantasy/features/picks/data/repositories/picks_repository_impl.dart';
import 'package:fantasy/features/picks/data/repositories/player_event_history_repository_impl.dart';
import 'package:fantasy/features/picks/domain/repositories/picks_repository.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';
import 'package:fantasy/features/picks/presentation/cubit/picks_cubit.dart';
import 'package:fantasy/features/bootstrap/data/repositories/bootstrap_repository_impl.dart';
import 'package:fantasy/features/bootstrap/domain/repositories/bootstrap_repository.dart';
import 'package:fantasy/features/bootstrap/presentation/cubit/bootstrap_cubit.dart';
import 'package:fantasy/features/matches/data/repositories/matches_repository_impl.dart';
import 'package:fantasy/features/matches/data/datasources/premier_league_match_data_source.dart';
import 'package:fantasy/features/matches/data/repositories/match_details_repository_impl.dart';
import 'package:fantasy/features/matches/domain/repositories/match_details_repository.dart';
import 'package:fantasy/features/matches/presentation/cubit/match_details_cubit.dart';
import 'package:fantasy/features/matches/domain/repositories/matches_repository.dart';
import 'package:fantasy/features/matches/presentation/cubit/matches_cubit.dart';
import 'package:fantasy/features/home/domain/repositories/home_repository.dart';
import 'package:fantasy/features/home/data/repositories/home_repository_impl.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  // Core
  sl.registerLazySingleton<DioClient>(() => DioClient());

  // Repositories
  sl.registerLazySingleton<ManagerRepository>(
    () => ManagerRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<LeagueRepository>(() => LeagueRepositoryImpl(sl()));
  sl.registerLazySingleton<HistoryRepository>(
    () => HistoryRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<PicksRepository>(() => PicksRepositoryImpl(sl()));
  sl.registerLazySingleton<PlayerEventHistoryRepository>(
    () => PlayerEventHistoryRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<BootstrapRepository>(
    () => BootstrapRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<MatchesRepository>(
    () => MatchesRepositoryImpl(sl()),
  );
  sl.registerLazySingleton(() => PremierLeagueMatchDataSource());
  sl.registerLazySingleton<MatchDetailsRepository>(
    () => MatchDetailsRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<HomeRepository>(() => HomeRepositoryImpl(sl()));

  // Cubits (factory — new instance per page)
  sl.registerFactory<ManagerCubit>(() => ManagerCubit(sl()));
  sl.registerFactory<LeagueCubit>(() => LeagueCubit(sl()));
  sl.registerFactory<HistoryCubit>(() => HistoryCubit(sl()));
  sl.registerFactory<PicksCubit>(() => PicksCubit(sl(), sl()));
  sl.registerFactory<BootstrapCubit>(() => BootstrapCubit(sl()));
  sl.registerFactory<MatchesCubit>(() => MatchesCubit(sl(), sl()));
  sl.registerFactory<MatchDetailsCubit>(() => MatchDetailsCubit(sl()));
  sl.registerFactory<HomeCubit>(
    () => HomeCubit(
      managerRepository: sl(),
      bootstrapRepository: sl(),
      picksRepository: sl(),
      playerEventHistoryRepository: sl(),
      homeRepository: sl(),
    ),
  );
}
