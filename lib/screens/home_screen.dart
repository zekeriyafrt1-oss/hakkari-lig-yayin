import 'package:flutter/material.dart';

import '../config.dart';
import '../main.dart';
import '../models.dart';
import '../standings.dart';
import '../widgets/match_tile.dart';
import 'broadcast_screen.dart';
import 'match_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  var _tab = 0;
  late final Stream<LeagueSnapshot> _league = repo.watchLeague();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<LeagueSnapshot>(
      stream: _league,
      builder: (context, snap) {
        final league = snap.data ?? LeagueSnapshot.empty;
        final body = snap.hasError
            ? Center(child: Text('Veriler yüklenemedi: ${snap.error}'))
            : !snap.hasData
                ? const Center(child: CircularProgressIndicator())
                : switch (_tab) {
                    0 => _MatchesTab(league: league),
                    1 => _FixtureTab(league: league),
                    2 => _StandingsTab(league: league),
                    _ => BroadcastScreen(league: league),
                  };
        return Scaffold(
          appBar: AppBar(
            title: const Text(AppConfig.leagueName),
            bottom: AppConfig.hasBackend
                ? null
                : const PreferredSize(
                    preferredSize: Size.fromHeight(20),
                    child: Text('Demo modu: örnek veriler gösteriliyor',
                        style: TextStyle(fontSize: 12)),
                  ),
          ),
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.live_tv), label: 'Maçlar'),
              NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Fikstür'),
              NavigationDestination(icon: Icon(Icons.leaderboard), label: 'Puan'),
              NavigationDestination(icon: Icon(Icons.videocam), label: 'Yayın'),
            ],
          ),
        );
      },
    );
  }
}

void openMatch(BuildContext context, Match m) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(matchId: m.id)));
}

class _MatchesTab extends StatelessWidget {
  const _MatchesTab({required this.league});
  final LeagueSnapshot league;

  @override
  Widget build(BuildContext context) {
    final live = league.matches.where((m) => m.status == MatchStatus.live).toList();
    final upcoming = league.matches.where((m) => m.status == MatchStatus.scheduled).take(6).toList();
    final results = league.matches.where((m) => m.status == MatchStatus.finished).toList().reversed.take(6).toList();

    Widget section(String title, List<Match> items, String empty) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
            if (items.isEmpty)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(empty)),
            for (final m in items)
              MatchTile(match: m, league: league, onTap: () => openMatch(context, m)),
          ],
        );

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        section('Şu an canlı', live, 'Şu anda canlı maç yok.'),
        section('Yaklaşan maçlar', upcoming, 'Planlanmış maç yok.'),
        section('Son sonuçlar', results, 'Henüz oynanmış maç yok.'),
      ],
    );
  }
}

class _FixtureTab extends StatelessWidget {
  const _FixtureTab({required this.league});
  final LeagueSnapshot league;

  @override
  Widget build(BuildContext context) {
    final weeks = <int, List<Match>>{};
    for (final m in league.matches) {
      weeks.putIfAbsent(m.week, () => []).add(m);
    }
    final keys = weeks.keys.toList()..sort();
    if (keys.isEmpty) return const Center(child: Text('Fikstür henüz girilmedi.'));
    return ListView(
      children: [
        for (final w in keys) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('$w. Hafta', style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final m in weeks[w]!)
            MatchTile(match: m, league: league, onTap: () => openMatch(context, m)),
        ],
      ],
    );
  }
}

class _StandingsTab extends StatelessWidget {
  const _StandingsTab({required this.league});
  final LeagueSnapshot league;

  @override
  Widget build(BuildContext context) {
    final rows = computeStandings(league);
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 16,
          columns: const [
            DataColumn(label: Text('#')),
            DataColumn(label: Text('Takım')),
            DataColumn(label: Text('O'), numeric: true),
            DataColumn(label: Text('G'), numeric: true),
            DataColumn(label: Text('B'), numeric: true),
            DataColumn(label: Text('M'), numeric: true),
            DataColumn(label: Text('AV'), numeric: true),
            DataColumn(label: Text('P'), numeric: true),
          ],
          rows: [
            for (var i = 0; i < rows.length; i++)
              DataRow(cells: [
                DataCell(Text('${i + 1}')),
                DataCell(Text(league.teamName(rows[i].teamId))),
                DataCell(Text('${rows[i].played}')),
                DataCell(Text('${rows[i].won}')),
                DataCell(Text('${rows[i].drawn}')),
                DataCell(Text('${rows[i].lost}')),
                DataCell(Text('${rows[i].goalDiff}')),
                DataCell(Text('${rows[i].points}',
                    style: const TextStyle(fontWeight: FontWeight.bold))),
              ]),
          ],
        ),
      ),
    );
  }
}
