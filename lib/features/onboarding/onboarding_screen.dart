import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/net_image.dart';
import '../../data/models/common.dart';

/// Competitions offered on the last onboarding page.
const onboardingLeagues = <LeagueRef>[
  LeagueRef(
    slug: 'premier-league',
    name: 'Premier League',
    country: 'England',
    badge: 'https://almanacstats.com/media/league/badge/34_200.png',
  ),
  LeagueRef(
    slug: 'laliga',
    name: 'LaLiga',
    country: 'Spain',
    badge: 'https://almanacstats.com/media/league/badge/28_200.png',
  ),
  LeagueRef(
    slug: 'uefa-champions-league',
    name: 'Champions League',
    badge: 'https://almanacstats.com/media/league/badge/17_200.png',
  ),
  LeagueRef(
    slug: 'serie-a',
    name: 'Serie A',
    country: 'Italy',
    badge: 'https://almanacstats.com/media/league/badge/38_200.png',
  ),
  LeagueRef(
    slug: 'bundesliga',
    name: 'Bundesliga',
    country: 'Germany',
    badge: 'https://almanacstats.com/media/league/badge/6_200.png',
  ),
  LeagueRef(
    slug: 'ligue-1',
    name: 'Ligue 1',
    country: 'France',
    badge: 'https://almanacstats.com/media/league/badge/32_200.png',
  ),
  LeagueRef(
    slug: 'uefa-europa-league',
    name: 'Europa League',
    badge: 'https://almanacstats.com/media/league/badge/26_200.png',
  ),
  LeagueRef(slug: 'world-cup', name: 'World Cup', badge: 'https://almanacstats.com/media/league/badge/31_200.png'),
];

/// Clubs and national teams offered on the last onboarding page (slugs
/// checked against /v1/menu/teams).
const onboardingTeams = <TeamRef>[
  TeamRef(
    slug: 'real-madrid-club-de-futbol',
    name: 'Real Madrid',
    badge: 'https://almanacstats.com/media/team/badge/518_200.png',
  ),
  TeamRef(
    slug: 'futbol-club-barcelona',
    name: 'Barcelona',
    badge: 'https://almanacstats.com/media/team/badge/139_200.png',
  ),
  TeamRef(
    slug: 'arsenal-football-club',
    name: 'Arsenal',
    badge: 'https://almanacstats.com/media/team/badge/72_200.png',
  ),
  TeamRef(
    slug: 'liverpool-football-club',
    name: 'Liverpool',
    badge: 'https://almanacstats.com/media/team/badge/389_200.png',
  ),
  TeamRef(
    slug: 'manchester-city-football-club',
    name: 'Manchester City',
    badge: 'https://almanacstats.com/media/team/badge/354_200.png',
  ),
  TeamRef(
    slug: 'manchester-united-football-club',
    name: 'Manchester United',
    badge: 'https://almanacstats.com/media/team/badge/810_200.png',
  ),
  TeamRef(
    slug: 'chelsea-football-club',
    name: 'Chelsea',
    badge: 'https://almanacstats.com/media/team/badge/644_200.png',
  ),
  TeamRef(
    slug: 'fc-bayern-munchen',
    name: 'Bayern München',
    badge: 'https://almanacstats.com/media/team/badge/334_200.png',
  ),
  TeamRef(
    slug: 'paris-saint-germain-football-club',
    name: 'Paris Saint-Germain',
    badge: 'https://almanacstats.com/media/team/badge/612_200.png',
  ),
  TeamRef(
    slug: 'juventus-football-club',
    name: 'Juventus',
    badge: 'https://almanacstats.com/media/team/badge/574_200.png',
  ),
  TeamRef(slug: 'inter', name: 'Inter', badge: 'https://almanacstats.com/media/team/badge/546_200.png'),
  TeamRef(
    slug: 'associazione-calcio-milan',
    name: 'AC Milan',
    badge: 'https://almanacstats.com/media/team/badge/569_200.png',
  ),
  TeamRef(
    slug: 'club-atletico-de-madrid-s-a-d',
    name: 'Atlético Madrid',
    badge: 'https://almanacstats.com/media/team/badge/135_200.png',
  ),
  TeamRef(
    slug: 'borussia-dortmund',
    name: 'Borussia Dortmund',
    badge: 'https://almanacstats.com/media/team/badge/188_200.png',
  ),
  TeamRef(
    slug: 'argentina',
    name: 'Argentina',
    flag: 'https://almanacstats.com/media/country/flag/9_320.png',
    national: true,
  ),
  TeamRef(
    slug: 'brazil',
    name: 'Brazil',
    flag: 'https://almanacstats.com/media/country/flag/33_320.png',
    national: true,
  ),
];

class _PageInfo {
  const _PageInfo(this.title, this.body);

  final String title;
  final String body;
}

const _pages = [
  _PageInfo(
    'Live scores in real time',
    'Every goal, card and kick-off across 1,100+ competitions, refreshed as it happens.',
  ),
  _PageInfo(
    'Deep match stats & lineups',
    'Formations on the pitch, player ratings, xG, possession, head-to-head and form.',
  ),
  _PageInfo(
    'Tables, scorers & transfers',
    'Standings for the current season, top scorers, record transfers and the World Cup.',
  ),
  _PageInfo(
    'Follow your favourites',
    'Pick teams and leagues to see their live games, next fixtures and results first.',
  ),
];

/// First-launch introduction: four pages with animated illustrations (drawn
/// in Flutter, no image assets), a dot indicator, Skip, and a final page
/// where the user picks favourite leagues and teams.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.animate = true, this.initialPage = 0});

  /// Screenshots and tests turn off the looping illustration animation.
  final bool animate;
  final int initialPage;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with SingleTickerProviderStateMixin {
  late final PageController _pager = PageController(initialPage: widget.initialPage);
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  late double _page = widget.initialPage.toDouble();
  final _teams = <String>{};
  final _leagues = <String>{};

  bool get _isLast => _page.round() == _pages.length - 1;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _loop.repeat();
    } else {
      _loop.value = 0.6;
    }
    _pager.addListener(() => setState(() => _page = _pager.page ?? _page));
  }

  @override
  void dispose() {
    _pager.dispose();
    _loop.dispose();
    super.dispose();
  }

  Future<void> _finish({required bool savePicks}) async {
    if (savePicks && (_teams.isNotEmpty || _leagues.isNotEmpty)) {
      await ref
          .read(favoritesProvider.notifier)
          .addAll(
            teams: onboardingTeams.where((t) => _teams.contains(t.slug)).toList(),
            leagues: onboardingLeagues.where((l) => _leagues.contains(l.slug)).toList(),
          );
    }
    await ref.read(onboardingCompletedProvider.notifier).complete();
    if (!mounted) return;
    context.go(_teams.isNotEmpty || _leagues.isNotEmpty ? '/favorites' : '/matches');
  }

  void _next() {
    if (_isLast) {
      _finish(savePicks: true);
    } else {
      _pager.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picks = _teams.length + _leagues.length;
    return Theme(
      data: AppTheme.dark(),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: AppColors.navy800,
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      const SizedBox(width: 20),
                      const _MiniLogo(),
                      const Spacer(),
                      AnimatedOpacity(
                        opacity: _isLast ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: TextButton(
                          key: const Key('onboarding-skip'),
                          onPressed: _isLast ? null : () => _finish(savePicks: false),
                          child: const Text('Skip'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pager,
                    itemCount: _pages.length,
                    itemBuilder: (context, i) {
                      final offset = (i - _page).clamp(-1.0, 1.0);
                      final info = _pages[i];
                      final isPicker = i == _pages.length - 1;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          children: [
                            Expanded(
                              flex: isPicker ? 4 : 6,
                              child: Transform.translate(
                                // Parallax: the art moves faster than the page.
                                offset: Offset(offset * 120, 0),
                                child: Opacity(
                                  opacity: (1 - offset.abs() * 0.8).clamp(0, 1),
                                  child: AnimatedBuilder(
                                    animation: _loop,
                                    builder: (context, _) => _Illustration(index: i, t: _loop.value),
                                  ),
                                ),
                              ),
                            ),
                            Transform.translate(
                              offset: Offset(offset * 40, 0),
                              child: Column(
                                children: [
                                  Text(
                                    info.title,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    info.body,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white70, height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                            if (isPicker)
                              Expanded(
                                flex: 6,
                                child: _Picker(teams: _teams, leagues: _leagues, onChanged: () => setState(() {})),
                              )
                            else
                              const Spacer(flex: 1),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: Row(
                    children: [
                      _Dots(count: _pages.length, page: _page),
                      const Spacer(),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: FilledButton(
                          key: ValueKey(_isLast ? 'onboarding-start' : 'onboarding-next'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.green,
                            foregroundColor: AppColors.navy900,
                            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                            textStyle: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          onPressed: _next,
                          child: Text(_isLast ? (picks == 0 ? 'Get started' : 'Get started · $picks') : 'Next'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniLogo extends StatelessWidget {
  const _MiniLogo();

  @override
  Widget build(BuildContext context) => const Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: 'Goal',
          style: TextStyle(color: Colors.white),
        ),
        TextSpan(
          text: 'Pulse',
          style: TextStyle(color: AppColors.green),
        ),
      ],
    ),
    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
  );
}

/// Dots that stretch for the current page and follow the swipe.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.page});

  final int count;
  final double page;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('onboarding-dots'),
      children: [
        for (var i = 0; i < count; i++)
          () {
            final active = (1 - (page - i).abs()).clamp(0.0, 1.0);
            return Container(
              margin: const EdgeInsets.only(right: 6),
              width: 8 + 16 * active,
              height: 8,
              decoration: BoxDecoration(
                color: Color.lerp(Colors.white24, AppColors.green, active),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }(),
      ],
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({required this.teams, required this.leagues, required this.onChanged});

  final Set<String> teams;
  final Set<String> leagues;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget chip({
      required String key,
      required String label,
      String? image,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return FilterChip(
        key: Key('pick-$key'),
        selected: selected,
        showCheckmark: false,
        avatar: NetImage(url: image, size: 20, radius: 3),
        label: Text(label),
        labelStyle: TextStyle(color: selected ? AppColors.navy900 : Colors.white, fontWeight: FontWeight.w700),
        selectedColor: AppColors.green,
        backgroundColor: AppColors.navy600,
        side: BorderSide(color: selected ? AppColors.green : Colors.white12),
        onSelected: (_) {
          onTap();
          onChanged();
        },
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      children: [
        Text('Leagues', style: theme.textTheme.titleSmall?.copyWith(color: Colors.white70)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final l in onboardingLeagues)
              chip(
                key: l.slug,
                label: l.name,
                image: l.badge,
                selected: leagues.contains(l.slug),
                onTap: () => leagues.contains(l.slug) ? leagues.remove(l.slug) : leagues.add(l.slug),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Teams', style: theme.textTheme.titleSmall?.copyWith(color: Colors.white70)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in onboardingTeams)
              chip(
                key: t.slug,
                label: t.name,
                image: t.crest,
                selected: teams.contains(t.slug),
                onTap: () => teams.contains(t.slug) ? teams.remove(t.slug) : teams.add(t.slug),
              ),
          ],
        ),
      ],
    );
  }
}

/// Illustration for page [index] at loop time [t] (0..1).
class _Illustration extends StatelessWidget {
  const _Illustration({required this.index, required this.t});

  final int index;
  final double t;

  @override
  Widget build(BuildContext context) {
    final painter = switch (index) {
      0 => _LiveScorePainter(t),
      1 => _PitchStatsPainter(t),
      2 => _TablePainter(t),
      _ => _StarsPainter(t),
    };
    return Center(
      child: AspectRatio(aspectRatio: 1, child: CustomPaint(painter: painter)),
    );
  }
}

Paint _fill(Color c) => Paint()..color = c;

RRect _card(Rect r) => RRect.fromRectAndRadius(r, const Radius.circular(18));

/// Page 1: a scoreboard card with a pulsing live dot, a ticking minute and
/// a goal flash.
class _LiveScorePainter extends CustomPainter {
  _LiveScorePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final glowR = w * (0.38 + 0.03 * math.sin(t * 2 * math.pi));
    canvas.drawCircle(
      size.center(Offset.zero),
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.green.withValues(alpha: 0.25), AppColors.green.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: size.center(Offset.zero), radius: glowR)),
    );
    final card = Rect.fromCenter(center: size.center(Offset.zero), width: w * 0.82, height: w * 0.46);
    canvas.drawRRect(_card(card), _fill(AppColors.navy600));
    // Team crests.
    final crestR = w * 0.07;
    final left = Offset(card.left + card.width * 0.2, card.center.dy - w * 0.03);
    final right = Offset(card.right - card.width * 0.2, card.center.dy - w * 0.03);
    canvas.drawCircle(left, crestR, _fill(AppColors.home));
    canvas.drawCircle(right, crestR, _fill(AppColors.away));
    // Score: the away side scores halfway through the loop.
    final goal = t > 0.5;
    _text(canvas, goal ? '2 - 2' : '2 - 1', card.center.translate(0, -w * 0.04), w * 0.1, Colors.white);
    final minute = 67 + (t * 8).floor();
    _text(canvas, "$minute'", card.center.translate(0, w * 0.07), w * 0.045, AppColors.live);
    final pulse = (math.sin(t * 2 * math.pi * 4) + 1) / 2;
    canvas.drawCircle(card.topLeft.translate(w * 0.07, w * 0.07), w * 0.018, _fill(AppColors.live));
    canvas.drawCircle(
      card.topLeft.translate(w * 0.07, w * 0.07),
      w * (0.018 + 0.02 * pulse),
      _fill(AppColors.live.withValues(alpha: 0.35 * (1 - pulse))),
    );
    _text(canvas, 'LIVE', card.topLeft.translate(w * 0.15, w * 0.07), w * 0.035, AppColors.live);
    if (goal) {
      final f = ((t - 0.5) / 0.25).clamp(0.0, 1.0);
      final banner = Rect.fromCenter(
        center: Offset(card.center.dx, card.bottom + w * 0.08),
        width: w * 0.42 * Curves.easeOutBack.transform(f),
        height: w * 0.1,
      );
      if (banner.width > 4) {
        canvas.drawRRect(RRect.fromRectAndRadius(banner, Radius.circular(w * 0.05)), _fill(AppColors.green));
        if (f > 0.6) _text(canvas, 'GOAL!', banner.center, w * 0.05, AppColors.navy900);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LiveScorePainter old) => old.t != t;
}

/// Page 2: a pitch whose players slide into a 4-3-3, with stat bars.
class _PitchStatsPainter extends CustomPainter {
  _PitchStatsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final pitch = Rect.fromLTWH(w * 0.12, w * 0.04, w * 0.76, w * 0.62);
    canvas.drawRRect(_card(pitch), _fill(const Color(0xFF1C7A45)));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white38;
    canvas.drawLine(Offset(pitch.left, pitch.center.dy), Offset(pitch.right, pitch.center.dy), line);
    canvas.drawCircle(pitch.center, w * 0.07, line);
    final appear = Curves.easeOutCubic.transform((t / 0.4).clamp(0.0, 1.0));
    const rows = [1, 4, 3, 3];
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < rows[r]; c++) {
        final x = pitch.left + pitch.width * (c + 1) / (rows[r] + 1);
        final y = pitch.bottom - pitch.height * (0.1 + r * 0.26);
        final start = Offset(pitch.center.dx, pitch.bottom);
        final p = Offset.lerp(start, Offset(x, y), appear)!;
        canvas.drawCircle(p, w * 0.03, _fill(r == 0 ? AppColors.yellowCard : AppColors.green));
        canvas.drawCircle(
          p,
          w * 0.03,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white,
        );
      }
    }
    // Stat bars grow in after the players.
    final grow = Curves.easeOut.transform(((t - 0.3) / 0.4).clamp(0.0, 1.0));
    const stats = [0.62, 0.45, 0.7];
    for (var i = 0; i < stats.length; i++) {
      final y = pitch.bottom + w * (0.08 + i * 0.08);
      final full = Rect.fromLTWH(pitch.left, y, pitch.width, w * 0.035);
      canvas.drawRRect(RRect.fromRectAndRadius(full, const Radius.circular(8)), _fill(AppColors.away));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(full.left, full.top, full.width * stats[i] * grow, full.height),
          const Radius.circular(8),
        ),
        _fill(AppColors.green),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PitchStatsPainter old) => old.t != t;
}

/// Page 3: league table rows sliding in, with a trophy that bobs.
class _TablePainter extends CustomPainter {
  _TablePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const widths = [0.9, 0.78, 0.7, 0.6, 0.5];
    for (var i = 0; i < widths.length; i++) {
      final f = Curves.easeOutCubic.transform(((t - i * 0.06) / 0.35).clamp(0.0, 1.0));
      final y = w * (0.34 + i * 0.12);
      final row = Rect.fromLTWH(w * 0.1 + (1 - f) * w * 0.6, y, w * 0.8, w * 0.09);
      canvas.drawRRect(
        RRect.fromRectAndRadius(row, const Radius.circular(12)),
        _fill(AppColors.navy600.withValues(alpha: f)),
      );
      canvas.drawCircle(
        row.centerLeft.translate(w * 0.06, 0),
        w * 0.025,
        _fill(i < 2 ? AppColors.green : Colors.white38),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(row.left + w * 0.13, row.center.dy - w * 0.012, row.width * 0.5 * widths[i], w * 0.024),
          const Radius.circular(6),
        ),
        _fill(Colors.white54),
      );
      _text(canvas, '${(widths[i] * 50).round()}', row.centerRight.translate(-w * 0.07, 0), w * 0.04, Colors.white);
    }
    final bob = math.sin(t * 2 * math.pi) * w * 0.015;
    final c = Offset(w * 0.5, w * 0.16 + bob);
    final gold = _fill(AppColors.yellowCard);
    final cup = Path()
      ..moveTo(c.dx - w * 0.09, c.dy - w * 0.08)
      ..lineTo(c.dx + w * 0.09, c.dy - w * 0.08)
      ..quadraticBezierTo(c.dx + w * 0.08, c.dy + w * 0.05, c.dx, c.dy + w * 0.06)
      ..quadraticBezierTo(c.dx - w * 0.08, c.dy + w * 0.05, c.dx - w * 0.09, c.dy - w * 0.08);
    canvas.drawPath(cup, gold);
    canvas.drawRect(Rect.fromCenter(center: c.translate(0, w * 0.085), width: w * 0.03, height: w * 0.05), gold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c.translate(0, w * 0.115), width: w * 0.12, height: w * 0.025),
        const Radius.circular(4),
      ),
      gold,
    );
  }

  @override
  bool shouldRepaint(covariant _TablePainter old) => old.t != t;
}

/// Page 4: a star orbited by small crests.
class _StarsPainter extends CustomPainter {
  _StarsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final w = size.width;
    final colors = [AppColors.green, AppColors.away, AppColors.yellowCard, AppColors.live, Colors.white];
    for (var i = 0; i < colors.length; i++) {
      final a = t * 2 * math.pi + i * 2 * math.pi / colors.length;
      final p = c + Offset(math.cos(a), math.sin(a) * 0.55) * w * 0.36;
      canvas.drawCircle(p, w * 0.05, _fill(colors[i].withValues(alpha: 0.9)));
    }
    final scale = 1 + 0.06 * math.sin(t * 2 * math.pi * 2);
    final r = w * 0.17 * scale;
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + i * math.pi / 5;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, _fill(AppColors.yellowCard));
  }

  @override
  bool shouldRepaint(covariant _StarsPainter old) => old.t != t;
}

void _text(Canvas canvas, String text, Offset center, double size, Color color) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      // Same family as the app theme (Roboto); canvas text has no theme.
      style: TextStyle(fontFamily: 'Roboto', color: color, fontSize: size, fontWeight: FontWeight.w900),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}
