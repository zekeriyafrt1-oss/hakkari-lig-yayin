import 'package:flutter_test/flutter_test.dart';
import 'package:hakkari_lig/models.dart';
import 'package:hakkari_lig/standings.dart';
import 'package:hakkari_lig/youtube.dart';

void main() {
  group('puan durumu', () {
    final teams = {
      1: const Team(id: 1, name: 'A'),
      2: const Team(id: 2, name: 'B'),
      3: const Team(id: 3, name: 'C'),
    };
    Match m(int id, int h, int a, int hs, int as_, [MatchStatus s = MatchStatus.finished]) => Match(
        id: id, week: 1, homeTeamId: h, awayTeamId: a, kickoffAt: DateTime(2026), status: s, homeScore: hs, awayScore: as_);

    test('galibiyet 3, beraberlik 1 puan; averaja göre sıralar', () {
      final rows = computeStandings(LeagueSnapshot(teams: teams, matches: [
        m(1, 1, 2, 3, 0),
        m(2, 2, 3, 1, 1),
        m(3, 3, 1, 2, 2),
      ]));
      expect(rows.map((r) => r.teamId), [1, 3, 2]);
      expect(rows[0].points, 4);
      expect(rows[0].goalDiff, 3);
      expect(rows[1].points, 2);
      expect(rows[2].points, 1);
    });

    test('canlı ve oynanmamış maçlar sayılmaz', () {
      final rows = computeStandings(LeagueSnapshot(teams: teams, matches: [
        m(1, 1, 2, 5, 0, MatchStatus.live),
        m(2, 2, 3, 0, 0, MatchStatus.scheduled),
      ]));
      expect(rows.every((r) => r.played == 0), isTrue);
    });
  });

  group('YouTube bağlantısı', () {
    test('farklı biçimleri tanır', () {
      expect(parseYoutubeId('dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(parseYoutubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=5'), 'dQw4w9WgXcQ');
      expect(parseYoutubeId('https://youtu.be/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(parseYoutubeId('https://www.youtube.com/live/dQw4w9WgXcQ?si=x'), 'dQw4w9WgXcQ');
      expect(parseYoutubeId('youtube.com/embed/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(parseYoutubeId('merhaba'), isNull);
    });
  });
}
