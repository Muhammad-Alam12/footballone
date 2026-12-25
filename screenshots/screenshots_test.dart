// Renders key screens to PNG with real fonts (not part of the CI suite).
// Run: flutter test screenshots/ --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goalpulse/core/widgets/net_image.dart';

import '../test/widget_test.dart' as w;

Future<void> loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/workspace/work/flutter341';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold', 'Roboto-Black']) {
    final bytes = File('$dir/$f.ttf').readAsBytesSync();
    roboto.addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons');
  icons.addFont(
    Future.value(ByteData.view(Uint8List.fromList(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync()).buffer)),
  );
  await icons.load();
}

void main() {
  setUpAll(() async {
    NetImage.disableNetwork = true;
    await loadFonts();
  });

  final shots = <String, (String, String?)>{
    'matches': ('/matches', null),
    'match_summary': ('/match/492125', null),
    'match_lineups': ('/match/492125', 'Lineups'),
    'match_stats': ('/match/492125', 'Stats'),
    'match_prediction': ('/match/492125', 'Prediction'),
    'match_h2h': ('/match/492125', 'H2H & Form'),
    'match_small_stats': ('/match/501941', 'Stats'),
    'league': ('/league/premier-league', null),
    'leagues': ('/leagues', null),
    'team': ('/team/chelsea-football-club', null),
    'team_squad': ('/team/chelsea-football-club', 'Squad'),
    'player': ('/player/lionel-messi', null),
    'worldcup': ('/worldcup', null),
    'worldcup_groups': ('/worldcup', 'Groups'),
    'transfers': ('/transfers', null),
    'more': ('/more', null),
    'search': ('/search', null),
    'favorites': ('/favorites', null),
  };

  for (final e in shots.entries) {
    testWidgets('shot ${e.key}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 892));
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(await w.appWith(e.value.$1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      if (e.value.$2 != null) await w.openTab(tester, e.value.$2!);
      await tester.pump(const Duration(milliseconds: 300));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/${e.key}.png'));
      expect(tester.takeException(), isNull);
      await w.unmount(tester);
    });
  }
}
