// Ekran görüntüleri üretir: flutter test screenshots/ --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hakkari_lig/data/league_repository.dart';
import 'package:hakkari_lig/main.dart' as app;
import 'package:hakkari_lig/screens/home_screen.dart';
import 'package:hakkari_lig/screens/match_screen.dart';
import 'package:hakkari_lig/screens/score_panel_screen.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final f in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    roboto.addFont(Future.value(ByteData.sublistView(File('$dir/$f').readAsBytesSync())));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())));
  await icons.load();
}

Widget _wrap(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B7F3B)),
        fontFamily: 'Roboto',
      ),
      home: child,
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('tr_TR');
    await _loadFonts();
    app.repo = DemoLeagueRepository();
  });

  Future<void> shot(WidgetTester t, Widget w, String name, {Size size = const Size(390, 844), Future<void> Function()? act}) async {
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    await t.pumpWidget(_wrap(w));
    await t.pumpAndSettle();
    if (act != null) {
      await act();
      await t.pumpAndSettle();
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
  }

  testWidgets('maclar', (t) => shot(t, const HomeScreen(), '1-maclar'));
  testWidgets('fikstur', (t) => shot(t, const HomeScreen(), '2-fikstur', act: () => t.tap(find.text('Fikstür'))));
  testWidgets('puan', (t) => shot(t, const HomeScreen(), '3-puan-durumu', act: () => t.tap(find.text('Puan'))));
  testWidgets('yayin', (t) => shot(t, const HomeScreen(), '4-yayin-menusu', act: () => t.tap(find.text('Yayın'))));
  testWidgets('mac', (t) => shot(t, const MatchScreen(matchId: 1), '5-mac-ozeti'));
  testWidgets('skor', (t) => shot(t, const ScorePanelScreen(matchId: 3), '6-skor-paneli'));
  testWidgets('yonetmen', (t) => shot(t, const DirectorMockup(), '7-ana-telefon-taslak', size: const Size(844, 390)));
}

/// Android'deki ana telefon ekranının düzenini gösteren taslak (gerçek ekran yerel Android kodudur).
class DirectorMockup extends StatelessWidget {
  const DirectorMockup({super.key});

  Widget _pitch(Color a, Color b, String text) => Container(
        decoration: BoxDecoration(gradient: LinearGradient(colors: [a, b], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        alignment: Alignment.center,
        child: Text(text, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      );

  Widget _thumb(String label, Color a, Color b, {bool live = false, bool empty = false}) => Expanded(
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(border: Border.all(color: live ? Colors.red : Colors.grey.shade800, width: live ? 3 : 1.5)),
          child: Stack(fit: StackFit.expand, children: [
            empty ? Container(color: Colors.black) : _pitch(a, b, ''),
            Positioned(
              left: 0,
              bottom: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
              ),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Row(children: [
        Expanded(
          flex: 2,
          child: Stack(fit: StackFit.expand, children: [
            _pitch(const Color(0xFF2E7D32), const Color(0xFF1B5E20), 'Yayındaki görüntü (Kamera 2)'),
            Positioned(
              left: 0,
              top: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: const Text('• CANLI · 2480 kbps', style: TextStyle(color: Colors.white, fontSize: 13)),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () {}, child: const Text('YAYINI DURDUR')),
            ),
          ]),
        ),
        Expanded(
          child: Column(children: [
            _thumb('Kamera 1  (geçmek için dokun)', const Color(0xFF388E3C), const Color(0xFF2E7D32)),
            _thumb('• Kamera 2  YAYINDA', const Color(0xFF2E7D32), const Color(0xFF1B5E20), live: true),
            _thumb('Kamera 3  (geçmek için dokun)', const Color(0xFF43A047), const Color(0xFF1B5E20)),
            _thumb('Kamera 4: yok', Colors.black, Colors.black, empty: true),
          ]),
        ),
      ]),
    );
  }
}
