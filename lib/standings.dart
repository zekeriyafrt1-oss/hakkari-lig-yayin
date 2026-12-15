import 'models.dart';

class StandingRow {
  final int teamId;
  int played = 0, won = 0, drawn = 0, lost = 0, goalsFor = 0, goalsAgainst = 0;

  StandingRow(this.teamId);

  int get goalDiff => goalsFor - goalsAgainst;
  int get points => won * 3 + drawn;
}

/// Bitmiş maçlardan puan durumunu hesaplar.
/// Sıralama: puan, averaj, atılan gol, takım adı.
List<StandingRow> computeStandings(LeagueSnapshot league) {
  final rows = {for (final id in league.teams.keys) id: StandingRow(id)};
  for (final m in league.matches) {
    if (m.status != MatchStatus.finished) continue;
    final h = rows.putIfAbsent(m.homeTeamId, () => StandingRow(m.homeTeamId));
    final a = rows.putIfAbsent(m.awayTeamId, () => StandingRow(m.awayTeamId));
    h
      ..played += 1
      ..goalsFor += m.homeScore
      ..goalsAgainst += m.awayScore;
    a
      ..played += 1
      ..goalsFor += m.awayScore
      ..goalsAgainst += m.homeScore;
    if (m.homeScore > m.awayScore) {
      h.won++;
      a.lost++;
    } else if (m.homeScore < m.awayScore) {
      a.won++;
      h.lost++;
    } else {
      h.drawn++;
      a.drawn++;
    }
  }
  final list = rows.values.toList()
    ..sort((x, y) {
      var c = y.points.compareTo(x.points);
      if (c != 0) return c;
      c = y.goalDiff.compareTo(x.goalDiff);
      if (c != 0) return c;
      c = y.goalsFor.compareTo(x.goalsFor);
      if (c != 0) return c;
      return league.teamName(x.teamId).compareTo(league.teamName(y.teamId));
    });
  return list;
}
