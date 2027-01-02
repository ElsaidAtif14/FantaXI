import 'package:dartz/dartz.dart';
import 'package:fantasy/core/constants/app_constants.dart';
import 'package:fantasy/core/error/expentions.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/core/network/data_cache_policy.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:fantasy/core/network/successful_request_cache.dart';
import 'package:fantasy/features/home/data/models/home_league_page.dart';
import 'package:fantasy/features/home/domain/repositories/home_repository.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';

class HomeRepositoryImpl implements HomeRepository {
  HomeRepositoryImpl(
    this._dioClient, {
    Duration fixturesTtl = DataCachePolicy.fixturesTtl,
    Duration leaguePageTtl = DataCachePolicy.leagueStandingsPageTtl,
  }) : _fixturesCache = SuccessfulRequestCache<int, List<FixtureModel>>(
         ttl: fixturesTtl,
       ),
       _leaguePageCache =
           SuccessfulRequestCache<(int, int), HomeLeaguePage>(
             ttl: leaguePageTtl,
           );

  final DioClient _dioClient;
  final SuccessfulRequestCache<int, List<FixtureModel>> _fixturesCache;
  final SuccessfulRequestCache<(int, int), HomeLeaguePage> _leaguePageCache;

  @override
  Future<Either<Failure, List<FixtureModel>>> getFixtures(
    int gameweek, {
    bool refresh = false,
  }) async {
    try {
      if (gameweek <= 0) {
        return Left(Failure(errMessage: 'Invalid gameweek.'));
      }
      final fixtures = await _fixturesCache.get(gameweek, () async {
        final data = await _dioClient.getList(
          AppConstants.fixtures,
          queryParams: {'event': gameweek},
        );
        return List<FixtureModel>.unmodifiable(
          data.map(FixtureModel.fromJson),
        );
      }, refresh: refresh);
      return Right(fixtures);
    } on ServerException catch (e) {
      return Left(Failure(errMessage: e.errorModel.errorMessage));
    } catch (e) {
      return Left(Failure(errMessage: e.toString()));
    }
  }

  @override
  Future<Either<Failure, HomeLeaguePage>> getLeagueStandingsPage(
    int leagueId,
    int page, {
    bool refresh = false,
  }) async {
    try {
      if (leagueId <= 0 || page <= 0) {
        return Left(Failure(errMessage: 'Invalid league ID or page.'));
      }
      final result = await _leaguePageCache.get((leagueId, page), () async {
        final data = await _dioClient.get(
          AppConstants.leagueStandings(leagueId),
          queryParams: {'page_standings': page},
        );
        return HomeLeaguePage.fromJson(data, page: page);
      }, refresh: refresh);
      return Right(result);
    } on ServerException catch (e) {
      return Left(Failure(errMessage: e.errorModel.errorMessage));
    } catch (e) {
      return Left(Failure(errMessage: e.toString()));
    }
  }
}
