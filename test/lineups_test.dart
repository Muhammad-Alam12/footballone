// Lineups: placement from the API grid, fallbacks, event marks and the
// full-pitch widget, against real match fixtures (PL 501967 Chelsea v Aston
// Villa, LaLiga 501968 Athletic v Betis, captured 2026-12-25).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/theme/app_theme.dart';
import 'package:goalpulse/core/utils/json.dart';
import 'package:goalpulse/core/widgets/net_image.dart';
import 'package:goalpulse/data/models/match_detail.dart';
import 'package:goalpulse/features/match_detail/tabs/lineups_tab.dart';

import 'helpers.dart';

MatchDetail detail(String name) => MatchDetail.fromJson(fixtureMap(name));

/// Same match with the grid removed (formation fallback) or the grid and
/// formation removed (position fallback).
MatchDetail stripped(String name, {required bool keepFormation}) {
  final j = fixtureMap(name);
  final lineups = asMap(j['lineups']);
  Map<String, dynamic> strip(dynamic side) {
    final s = Map<String, dynamic>.from(asMap(side));
    s['start'] = [
      for (final p in asList(s['start'])) {...asMap(p), 'grid': null},
    ];
    if (!keepFormation) s['formation'] = null;
    return s;
  }

  return MatchDetail.fromJson({
    ...j,
    'lineups': {'home': strip(lineups['home']), 'away': strip(lineups['away'])},
  });
}

List<String> names(List<LineupPlayer> row) => row.map((p) => p.name).toList();

void main() {
  setUpAll(() => NetImage.disableNetwork = true);

  group('placement', () {
    test('grid rows follow the formation 4-2-3-1, left to right by column', () {
      final d = detail('match_detail_lineups_pl');
      final home = d.lineupHome!.placed()!;
      expect(home.fromGrid, isTrue);
      expect(home.rows.map((r) => r.length), [1, 4, 2, 3, 1]);
      expect(d.lineupHome!.formation, '4-2-3-1');
      expect(names(home.rows[0]), ['E. Martínez']);
      // Column 1 is the left flank: Chavarría (LB) ... Gusto (RB).
      expect(names(home.rows[1]), ['Pep Chavarría', 'L. Colwill', 'Joshua Kofi Acheampong', 'M. Gusto']);
      expect(names(home.rows[3]), ['Pedro Neto', 'M. Rogers', 'Estêvão']);
      final away = d.lineupAway!.placed()!;
      expect(names(away.rows[1]), ['I. Maatsen', 'Pau Torres', 'T. Harwood-Bellis', 'M. Cash']);
    });

    test('4-3-3 from another league has the right row sizes', () {
      final d = detail('match_detail_lineups_laliga');
      expect(d.lineupHome!.placed()!.rows.map((r) => r.length), [1, 4, 2, 3, 1]);
      expect(names(d.lineupHome!.placed()!.rows[1]).first, 'Yuri');
    });

    test('no grid: rows from the formation string, left to right', () {
      final d = stripped('match_detail_lineups_pl', keepFormation: true);
      final p = d.lineupHome!.placed()!;
      expect(p.fromGrid, isFalse);
      expect(p.rows.map((r) => r.length), [1, 4, 2, 3, 1]);
      expect(names(p.rows[1]), ['Pep Chavarría', 'L. Colwill', 'Joshua Kofi Acheampong', 'M. Gusto']);
    });

    test('no grid and no formation: lines by position G/D/M/F', () {
      final d = stripped('match_detail_lineups_pl', keepFormation: false);
      final p = d.lineupAway!.placed()!;
      expect(p.fromGrid, isFalse);
      expect(p.rows.map((r) => r.length), [1, 4, 5, 1]);
      expect(p.rows.first.single.pos, 'G');
      expect(p.rows.last.single.name, 'N. Jackson');
    });
  });

  group('marks from the timeline', () {
    test('goals, cards and substitutions land on the right players', () {
      final d = detail('match_detail_lineups_pl');
      final home = d.lineupHome!.marks(events: d.events, players: d.playersHome, isHome: true);
      final away = d.lineupAway!.marks(events: d.events, players: d.playersAway, isHome: false);
      LineupMarks of(Map<LineupPlayer, LineupMarks> m, String name) =>
          m.entries.firstWhere((e) => e.key.name == name).value;

      expect(of(away, 'Alysson Edward').goals, 2); // event name " Alysson Edward Franco da Rocha"
      expect(of(away, 'Alysson Edward').yellow, isTrue);
      expect(of(away, 'Alysson Edward').subOff, '73');
      expect(of(away, 'J. Manzambi').assists, 2);
      expect(of(away, 'J.  McGinn').yellow, isTrue); // double space in the source
      expect(of(away, 'João Gomes').red, isTrue);
      expect(of(away, 'Z. Suzuki').yellow, isTrue);
      expect(of(home, 'R. Lavia').subOff, '62');
      expect(of(home, 'R. Lavia').replacedBy, 'João Pedro');
      expect(of(home, 'João Pedro').subOn, '62');
      expect(of(home, 'João Pedro').replaced, 'R. Lavia');
      expect(of(home, 'C. Palmer').subOn, '62');
      expect(of(home, 'L. Colwill').yellow, isTrue);
      // Ratings come from the per-player figures.
      expect(of(home, 'M. Caicedo').rating, closeTo(6.89, 0.001));
      expect(of(home, 'M. Caicedo').perf?.slug, 'moises-caicedo');
    });

    test('compound and abbreviated names match (LaLiga)', () {
      final d = detail('match_detail_lineups_laliga');
      final home = d.lineupHome!.marks(events: d.events, players: d.playersHome, isHome: true);
      LineupMarks of(String name) => home.entries.firstWhere((e) => e.key.name == name).value;
      expect(of('Ruíz de Galarreta').subOff, '27'); // "Iñigo Ruiz De Galarreta"
      expect(of('I. Williams').red, isTrue); // not Nico Williams
      expect(of('Nico Williams').red, isFalse);
      expect(of('Nico Williams').goals, 1);
      expect(of('Robert Navarro').goals, 1); // "Robert Navarro Muñoz"
      expect(of('Aymeric Laporte').yellow, isTrue);
    });

    test('name matching', () {
      expect(nameMatchScore('J.  McGinn', 'John McGinn'), greaterThan(0));
      expect(nameMatchScore('I. Williams', 'Nico Williams'), 0);
      expect(nameMatchScore('Pep Chavarría', 'Pep Chavarria'), 100);
      expect(pitchName('J.  McGinn'), 'McGinn');
      expect(pitchName('Alysson Edward'), 'Alysson Edward');
    });
  });

  group('full pitch widget', () {
    Future<void> pumpTab(WidgetTester tester, MatchDetail d) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SingleChildScrollView(child: LineupsTab(detail: d)),
          ),
        ),
      );
      await tester.pump();
    }

    Offset at(WidgetTester tester, String side, int number, String name) =>
        tester.getCenter(find.byKey(Key('pitch-$side-$number-$name')));

    testWidgets('home at the bottom, away at the top, flanks mirrored', (tester) async {
      final d = detail('match_detail_lineups_pl');
      await pumpTab(tester, d);
      final homeGk = at(tester, 'home', 1, 'E. Martínez');
      final awayGk = at(tester, 'away', 1, 'Z. Suzuki');
      expect(homeGk.dy, greaterThan(awayGk.dy));
      final homeStriker = at(tester, 'home', 18, 'D. Welbeck');
      final awayStriker = at(tester, 'away', 11, 'N. Jackson');
      // Lines go up from the home goal and down from the away goal and stay
      // in their own halves.
      expect(homeStriker.dy, lessThan(homeGk.dy));
      expect(awayStriker.dy, greaterThan(awayGk.dy));
      expect(homeStriker.dy, greaterThan(awayStriker.dy));
      // Home: right-back Gusto on the right, left-back Chavarría on the left.
      expect(at(tester, 'home', 27, 'M. Gusto').dx, greaterThan(at(tester, 'home', 29, 'Pep Chavarría').dx));
      // Away faces the other way: its right-back Cash is on the screen's left.
      expect(at(tester, 'away', 2, 'M. Cash').dx, lessThan(at(tester, 'away', 22, 'I. Maatsen').dx));
      expect(find.text('Gusto'), findsOneWidget);
      expect(find.text('McGinn'), findsOneWidget);
      expect(find.text("73'"), findsWidgets); // Alysson Edward came off
      expect(find.text('4-2-3-1'), findsNWidgets(2));
    });

    testWidgets('team selector switches coach and substitutes', (tester) async {
      await pumpTab(tester, detail('match_detail_lineups_pl'));
      expect(find.text('Xabi Alonso'), findsOneWidget);
      expect(find.textContaining("On 62' for Lavia"), findsOneWidget);
      final selector = find.byKey(const Key('lineup-team-selector'));
      await tester.ensureVisible(selector);
      await tester.tap(find.descendant(of: selector, matching: find.text('Aston Villa')));
      await tester.pumpAndSettle();
      expect(find.text('Unai Emery'), findsOneWidget);
      expect(find.textContaining("On 73' for Alysson Edward"), findsOneWidget);
    });

    testWidgets('fallback without grid still draws both teams on the pitch', (tester) async {
      await pumpTab(tester, stripped('match_detail_lineups_pl', keepFormation: false));
      expect(find.byKey(const Key('pitch-home-1-E. Martínez')), findsOneWidget);
      expect(find.byKey(const Key('pitch-away-11-N. Jackson')), findsOneWidget);
      expect(find.textContaining('Positions approximated'), findsOneWidget);
    });
  });
}
