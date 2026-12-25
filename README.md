# GoalPulse ⚽

<img src="docs/screenshots/icon.png" width="96" align="right" alt="GoalPulse icon">

Live football scores, fixtures, tables, lineups, stats, players and transfers, in a
fast Flutter app with a sporty dark-first Material 3 design (deep navy + pitch green).

Data: [almanacstats.com](https://almanacstats.com) (AlmanacStats public API).

## Features

| Area | What you get |
|---|---|
| **Matches** | Date strip (yesterday / today / tomorrow and a week either side) plus a calendar picker; **Live / Finished / Upcoming** tabs; matches grouped by competition with badges and flags; pulsing live minute; live data refreshes every 30 s while the screen is visible; featured matches carousel at the top. |
| **Match centre** | Header with score, status, live minute, half-time / extra-time / penalty scores, venue and referee. Tabs: **Summary** (timeline of goals with assists, cards, substitutions), **Lineups** (formation pitch view when the grid is available, list view otherwise, player ratings), **Stats** (possession, xG, shots, passes, cards… as comparison bars), **H2H & Form**, **Prediction** (model probabilities and market odds with implied probability — information only), **Injuries**. Every tab handles competitions that publish no data. |
| **Leagues** | Searchable list of 1,100+ competitions grouped by country, popular leagues, your followed leagues. League page with **Standings** (form dots, multi-group tables), **Fixtures**, **Results**, **Top scorers**, and a **season picker**. |
| **Teams** | Overview (next match, form, club info, league snapshot, World Cup 2026 record for national teams, honours), Matches (upcoming and results), Squad grouped by position with photos, age and appearances. |
| **Players** | Photo and bio, market value, career totals, current season by competition, profile radar, per-90 stats, recent match ratings, transfer history with fees, trophies and injury history. |
| **Search** | Teams and players (remote), competitions (local, accent-insensitive), quick suggestions and most valuable players. |
| **Favourites** | Star teams and leagues (stored on the device). The Favourites tab shows their live matches first, then the next fixtures and latest results. |
| **Transfers** | Record transfers (all-time or per season) and the most valuable players. |
| **World Cup 2026** | Overview and records, group tables, knockout bracket, leaders (goals, assists, cards), venues. |
| **Settings / About** | Dark / light / system theme, cache clearing, data-source info, attribution link and terms. |

Pull-to-refresh, shimmer skeletons, error states with retry, and an offline
banner with cached fallback are used throughout.

## Screenshots

Previews rendered from the saved API fixtures by `screenshots/screenshots_test.dart`
(crests and photos appear as placeholders there because network images are disabled in tests;
replace with device screenshots when you have them).

| Matches | Match summary | Lineups | Stats |
|---|---|---|---|
| ![](docs/screenshots/matches.png) | ![](docs/screenshots/match_summary.png) | ![](docs/screenshots/match_lineups.png) | ![](docs/screenshots/match_stats.png) |

| Prediction | League | Team | Player |
|---|---|---|---|
| ![](docs/screenshots/match_prediction.png) | ![](docs/screenshots/league.png) | ![](docs/screenshots/team.png) | ![](docs/screenshots/player.png) |

| World Cup 2026 | Transfers |
|---|---|
| ![](docs/screenshots/worldcup.png) | ![](docs/screenshots/transfers.png) |

| Splash | Onboarding 1 | Onboarding 2 | Onboarding 3 | Pick favourites |
|---|---|---|---|---|
| ![](docs/screenshots/splash.png) | ![](docs/screenshots/onboarding_1.png) | ![](docs/screenshots/onboarding_2.png) | ![](docs/screenshots/onboarding_3.png) | ![](docs/screenshots/onboarding_4.png) |

Full-pitch lineups (home bottom, away top): ![](docs/screenshots/match_lineups_pitch.png)

## What's new in 1.0.1

* **Missing matches fixed.** Days are requested in the phone's own time zone (`tz`), so
  late-evening and after-midnight kick-offs appear under the right day. Busy days with more
  than 200 matches (the API's page cap, no offset) are completed in the background by
  competition counts (`/v1/menu/counts`) and per-country requests.
* **No more old data.** League pages always ask for the **current season** (sorted
  correctly, including calendar-year leagues such as MLS), so top scorers are this season's
  and results no longer mix in last season; cups without a table show an empty state instead
  of an old 2024/25 table. Live data is cached 20 s and today's lists 60 s, expired disk
  entries are never served after a restart, error bodies are never cached, player form shows
  the latest games first, and stale "not started" fixtures are no longer listed as upcoming.
  An **"Updated hh:mm"** line shows when data was fetched; a **"Showing saved data"** banner
  appears whenever cached data is shown because the server could not be reached.
* **Team search** also uses `/v1/menu/teams`, which finds senior clubs (Juventus, Liverpool,
  Atlético) that the general search missed.
* **Lineups** on one full pitch from the API grid (column 1 = the team's left flank), with
  ratings, goals, cards, substitution minutes, coach and substitutes; formation or position
  fallback when no grid is published.
* **Splash and onboarding**: native navy splash, animated Flutter splash, and a four-page
  first-launch introduction with a favourite leagues/teams picker (Settings → Show the
  introduction again).

## Download

Every push to `main` runs GitHub Actions (analyze → tests → release APKs).
Open **Actions → Android CI → latest run → Artifacts** and download
`goalpulse-arm64-v8a` (fits almost every phone from 2017 on). The APKs are signed
with the debug key, so allow "Install unknown apps" for your file manager or browser.

## Architecture

```
lib/
  core/
    config/app_config.dart     # base URL, attribution, pacing, cache TTLs  ← one place to change
    network/api_client.dart    # dio + rate limiter + cache + offline fallback + in-flight de-dup
    network/rate_limiter.dart  # FIFO queue, ≥1 s between request starts
    cache/cache_store.dart     # MemoryCacheStore (LRU) + DiskCacheStore (files)
    providers/providers.dart   # Riverpod wiring (data source, repository, theme, favourites)
    router/app_router.dart     # go_router: StatefulShellRoute (5 tabs) + detail routes
    theme/, widgets/, utils/, error/
  data/
    models/                    # typed models built from real API JSON
    sources/football_data_source.dart       # the backend contract (interface)
    sources/almanac_stats_data_source.dart  # AlmanacStats implementation
    repository/football_repository.dart     # app logic: grouping, search, favourites feed
    favorites/favorites_store.dart          # SharedPreferences persistence
  features/
    matches/ match_detail/ leagues/ team/ player/ search/
    favorites/ transfers/ world_cup/ scorers/ more/ shell/
```

* **State management:** Riverpod (`FutureProvider.family` per screen/query, `Notifier` for theme and favourites).
* **Navigation:** go_router with a `StatefulShellRoute.indexedStack` for the bottom bar
  (Matches, Leagues, Favourites, Search, More); detail pages push full-screen.
* **Caching:** two levels — memory (LRU) and disk (files in the app cache directory) — with TTLs:

  | Data | TTL |
  |---|---|
  | Live matches, live match detail | 30 s |
  | Fixtures / results / team schedule | 5 min |
  | Standings, top scorers, World Cup tables | 30 min |
  | Leagues, team & player profiles, transfers | 24 h |
  | Finished match detail | 24 h |

  Pull-to-refresh bypasses a fresh entry. If the network fails, the last cached
  copy is shown (even if expired) and an "Offline · showing saved data" banner appears.
* **Rate limiting:** every request goes through one `RateLimiter` (≥ 1 s between request starts),
  identical concurrent requests share one network call, and images are loaded through
  `cached_network_image`.

### Swapping the data source (e.g. to API-Football)

Screens never call the API directly; they use `FootballDataSource` (through
`FootballRepository`). To switch providers:

1. Create `lib/data/sources/api_football_data_source.dart` implementing `FootballDataSource`
   and map the provider's JSON onto the existing models (`MatchSummary`, `MatchDetail`,
   `StandingsTable`, `TeamProfile`, `PlayerProfile`, …). AlmanacStats already uses
   API-Football's status codes (`NS`, `1H`, `HT`, `FT`…), lineup grid format (`"row:col"`)
   and event shapes, so most mapping is direct.
2. Reuse `ApiClient` for pacing and caching; add the API key as a Dio header
   (e.g. `x-apisports-key`) when you build the client.
3. Change `AppConfig.baseUrl` and return your class from `footballDataSourceProvider`
   in `lib/core/providers/providers.dart`:

   ```dart
   final footballDataSourceProvider = Provider<FootballDataSource>(
     (ref) => ApiFootballDataSource(ref.watch(apiClientProvider)),
   );
   ```
4. Update `AppConfig.attributionLabel` / `attributionUrl` to the new provider's terms.

No widget changes are needed. `test/helpers.dart` contains `FixtureDataSource`, a
second implementation that serves saved JSON — a working example of the contract.

## Development

Requirements: Flutter 3.41.x (Dart 3.11), Android SDK for device builds.

```bash
flutter pub get
flutter analyze
flutter test                       # unit + widget tests (offline, from saved real API JSON)
flutter run                        # on a device or emulator
flutter build apk --release --split-per-abi
```

Extra tools (not part of CI):

```bash
flutter test tool/live_api_test.dart                 # end-to-end check against the live API
flutter test tool/audit_live_test.dart               # every screen's data path vs the live API (report in build/)
flutter test tool/verify_fixes_live_test.dart        # live check of the 1.0.1 data fixes
dart run flutter_native_splash:create                # regenerate the native splash
flutter test screenshots/ --update-goldens           # re-render the screen previews (screenshots/out/)
dart run flutter_launcher_icons                      # regenerate launcher icons from assets/icon/
```

Tests cover JSON parsing for every model (from real responses saved in `test/fixtures/`,
including competitions that return empty lineups/stats), the rate limiter (injected clock),
memory/disk caches, the API client (TTL, force refresh, disk fallback, offline stale data,
404 mapping, request de-duplication), repository logic (grouping, search, favourites feed and
persistence), and widget tests for the shell, match centre tabs and detail pages.

Android: package `com.muhammadalam.goalpulse`, minSdk 24 (Flutter 3.41's minimum; meets 21+),
target/compile SDK 36, NDK r28 and uncompressed native libraries for 16 KB page-size devices
(verified in CI by `tool/ci/check_16kb.sh`), `INTERNET` permission.

## Data source, attribution and terms

All football data comes from the free **AlmanacStats public API**
(`https://api.almanacstats.com`, no key). GoalPulse follows its terms:

* **Attribution** — a visible "Data: almanacstats.com" link on the About screen and at the
  foot of every match screen and list.
* **Fair use** — about one request per second (enforced by the client-side rate limiter) and
  responses are cached on the device.
* **No resale** — the data is shown to the app's user only and is not redistributed or sold.

Predictions and odds are presented as probabilities for information only; GoalPulse does not
offer or promote betting. Dates in the Matches tab are requested by the phone's local
calendar day (the API's `tz` parameter).

Known API limits: player search returns only the closest player per query; some small
competitions publish no top scorers, lineups or squads; squads (`/roster`, capped at 100)
include former players; a player's season figures are the latest season the source has
published, without a season label.
