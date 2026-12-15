import 'package:flutter/material.dart';

import '../main.dart';
import '../models.dart';
import '../youtube.dart';

/// Yayın sırasında skor, olay ve önemli an girişi.
class ScorePanelScreen extends StatefulWidget {
  const ScorePanelScreen({super.key, required this.matchId});
  final int matchId;

  @override
  State<ScorePanelScreen> createState() => _ScorePanelScreenState();
}

class _ScorePanelScreenState extends State<ScorePanelScreen> {
  late final Stream<LeagueSnapshot> _league = repo.watchLeague();
  final _minute = TextEditingController();

  int? get _minuteValue => int.tryParse(_minute.text.trim());

  int? _videoOffset(Match m) => m.streamStartedAt == null
      ? null
      : DateTime.now().difference(m.streamStartedAt!).inSeconds;

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
      }
    }
  }

  Future<void> _goal(Match m, String side) async {
    final player = await _askText('Golü atan oyuncu (isteğe bağlı)');
    await _run(() async {
      await repo.updateMatch(m.copyWith(
        homeScore: side == 'home' ? m.homeScore + 1 : m.homeScore,
        awayScore: side == 'away' ? m.awayScore + 1 : m.awayScore,
      ));
      await repo.addEvent(
        matchId: m.id,
        type: EventType.goal,
        teamSide: side,
        minute: _minuteValue,
        playerName: (player == null || player.isEmpty) ? null : player,
        videoOffset: _videoOffset(m),
      );
    });
  }

  Future<void> _card(Match m, EventType type) async {
    final side = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Hangi takım?'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'home'), child: const Text('Ev sahibi')),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'away'), child: const Text('Deplasman')),
        ],
      ),
    );
    if (side == null) return;
    final player = await _askText('Oyuncu (isteğe bağlı)');
    await _run(() => repo.addEvent(
          matchId: m.id,
          type: type,
          teamSide: side,
          minute: _minuteValue,
          playerName: (player == null || player.isEmpty) ? null : player,
          videoOffset: _videoOffset(m),
        ));
  }

  Future<String?> _askText(String label) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Geç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Tamam')),
        ],
      ),
    );
  }

  Future<void> _setVideo(Match m) async {
    final text = await _askText('YouTube video bağlantısı');
    if (text == null || text.isEmpty) return;
    final id = parseYoutubeId(text);
    if (id == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Geçerli bir YouTube bağlantısı değil.')));
      }
      return;
    }
    await _run(() => repo.updateMatch(m.copyWith(youtubeVideoId: id)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<LeagueSnapshot>(
      stream: _league,
      builder: (context, snap) {
        final league = snap.data;
        final m = league?.matches.where((x) => x.id == widget.matchId).firstOrNull;
        if (league == null || m == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        }
        final home = league.teamName(m.homeTeamId);
        final away = league.teamName(m.awayTeamId);
        return Scaffold(
          appBar: AppBar(title: const Text('Skor paneli')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('$home ${m.homeScore} - ${m.awayScore} $away',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(switch (m.status) {
                MatchStatus.scheduled => 'Durum: başlamadı',
                MatchStatus.live => 'Durum: CANLI',
                MatchStatus.finished => 'Durum: bitti',
              }, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.smart_display),
                title: Text(m.youtubeVideoId == null ? 'YouTube videosu eklenmedi' : 'YouTube: ${m.youtubeVideoId}'),
                subtitle: const Text('İzleyicilerin uygulamada görmesi için yayın bağlantısını ekleyin'),
                trailing: TextButton(onPressed: () => _setVideo(m), child: const Text('Değiştir')),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: FilledButton(
                    onPressed: m.status == MatchStatus.scheduled
                        ? () => _run(() => repo.updateMatch(m.copyWith(status: MatchStatus.live, streamStartedAt: DateTime.now())))
                        : null,
                    child: const Text('Maç başladı'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: m.status == MatchStatus.live
                        ? () => _run(() => repo.updateMatch(m.copyWith(status: MatchStatus.finished)))
                        : null,
                    child: const Text('Maç bitti'),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: _minute,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Dakika (olaylara yazılır)'),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: FilledButton.tonal(onPressed: () => _goal(m, 'home'), child: Text('GOL\n$home', textAlign: TextAlign.center))),
                const SizedBox(width: 12),
                Expanded(child: FilledButton.tonal(onPressed: () => _goal(m, 'away'), child: Text('GOL\n$away', textAlign: TextAlign.center))),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _card(m, EventType.yellow), child: const Text('Sarı kart'))),
                const SizedBox(width: 12),
                Expanded(child: OutlinedButton(onPressed: () => _card(m, EventType.red), child: const Text('Kırmızı kart'))),
              ]),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.star),
                label: const Text('Önemli an (özete ekle)'),
                onPressed: () => _run(() => repo.addEvent(
                      matchId: m.id,
                      type: EventType.highlight,
                      minute: _minuteValue,
                      videoOffset: _videoOffset(m),
                    )),
              ),
              const SizedBox(height: 24),
              const Text('Yanlış girilen golü geri almak için skoru düzeltin:'),
              Row(children: [
                Expanded(child: TextButton(onPressed: m.homeScore > 0 ? () => _run(() => repo.updateMatch(m.copyWith(homeScore: m.homeScore - 1))) : null, child: Text('$home -1'))),
                Expanded(child: TextButton(onPressed: m.awayScore > 0 ? () => _run(() => repo.updateMatch(m.copyWith(awayScore: m.awayScore - 1))) : null, child: Text('$away -1'))),
              ]),
            ],
          ),
        );
      },
    );
  }
}
