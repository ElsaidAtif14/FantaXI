import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/home/data/models/home_league_page.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';

abstract class HomeRepository {
  Future<Either<Failure, List<FixtureModel>>> getFixtures(
    int gameweek, {
    bool refresh = false,
  });

  Future<Either<Failure, HomeLeaguePage>> getLeagueStandingsPage(
    int leagueId,
    int page, {
    bool refresh = false,
  });
}
