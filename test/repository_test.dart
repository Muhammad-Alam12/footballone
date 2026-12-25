import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/utils/json.dart';
import 'package:goalpulse/data/favorites/favorites_store.dart';
import 'package:goalpulse/data/models/common.dart';
import 'package:goalpulse/data/models/league.dart';
import 'package:goalpulse/data/models/match.dart';
import 'package:goalpulse/data/repository/football_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  test('groupByLeague puts favourites, then popular leagues first', () {
    final matches = [
      ...listOf(fixtureData('matches_finished'), MatchSummary.fromJson),
      ...listOf(fixtureData('featured'), MatchSummary.fromJson),
    ];
    final groups = FootballRepository.groupByLeague(matches, favoriteLeagues: {'liga-leumit'});
    expect(groups.first.league.slug, 'liga-leumit');
    expect(groups[1].league.slug, 'premier-league');
    expect(groups.expand((g) => g.matches).length, matches.length);
  });

  test('filterLeagues is accent-insensitive and ranks popular first', () {
    final leagues = listOf(fixtureData('leagues'), LeagueSummary.fromJson);
    final r = FootballRepository.filterLeagues(leagues, 'premier');
    expect(r.first.slug, 'premier-league');
    expect(FootballRepository.filterLeagues(leagues, 'Divisão'), isNotEmpty);
    expect(FootballRepository.filterLeagues(leagues, 'divisao'), isNotEmpty);
  });

  test('favourites feed collects live, upcoming and results', () async {
    final repo = FootballRepository(FixtureDataSource());
    final favs = Favorites(
      teams: const [TeamRef(slug: 'chelsea-football-club', name: 'Chelsea Football Club')],
      leagues: const [FavoriteLeague(slug: 'ligue-1-algeria', name: 'Ligue 1')],
    );
    final feed = await repo.favoritesFeed(favs);
    expect(feed.live.map((m) => m.league?.slug), contains('ligue-1-algeria'));
    expect(feed.upcoming, isNotEmpty);
    expect(feed.results, isNotEmpty);
  });

  test('favourites persist across store instances', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = FavoritesStore(prefs);
    await store.save(
      const Favorites(
        teams: [TeamRef(slug: 'arsenal-football-club', name: 'Arsenal Football Club', badge: 'b')],
        leagues: [FavoriteLeague(slug: 'premier-league', name: 'Premier League')],
      ),
    );
    final loaded = FavoritesStore(prefs).load();
    expect(loaded.hasTeam('arsenal-football-club'), isTrue);
    expect(loaded.teams.single.badge, 'b');
    expect(loaded.hasLeague('premier-league'), isTrue);
  });

  test('search merges remote teams with local leagues', () async {
    final repo = FootballRepository(FixtureDataSource());
    final r = await repo.search('chelsea');
    expect(r.teams.first.name, 'Chelsea Football Club', reason: 'senior team ranked above U18/W sides');
    expect((await repo.search('c')).isEmpty, isTrue);
  });
}
