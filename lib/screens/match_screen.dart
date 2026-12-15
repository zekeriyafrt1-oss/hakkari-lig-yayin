import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../main.dart';
import '../models.dart';
import '../widgets/match_tile.dart';

class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key, required this.matchId});
  final int matchId;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  late final Stream<LeagueSnapshot> _league = repo.watchLeague();
  late final Stream<List<MatchEvent>> _events = repo.watchEvents(widget.matchId);
  YoutubePlayerController? _player;
  String? _playerVideoId;

  YoutubePlayerController _playerFor(String videoId, bool live) {
    if (_player == null || _playerVideoId != videoId) {
      _player?.close();
      _playerVideoId = videoId;
      _player = YoutubePlayerController.fromVideoId(
        videoId: videoId,
        autoPlay: live,
        params: const YoutubePlayerParams(showFullscreenButton: true, strictRelatedVideos: true),
      );
    }
    return _player!;
  }

  @override
  void dispose() {
    _player?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<LeagueSnapshot>(
      stream: _league,
      builder: (context, snap) {
        final league = snap.data;
        final match = league?.matches.where((m) => m.id == widget.matchId).firstOrNull;
        if (league == null || match == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        }
        final videoId = match.youtubeVideoId;
        return Scaffold(
          appBar: AppBar(
            title: Text('${league.teamName(match.homeTeamId)} - ${league.teamName(match.awayTeamId)}'),
          ),
          body: ListView(
            children: [
              if (videoId != null && videoId.isNotEmpty)
                YoutubePlayer(controller: _playerFor(videoId, match.status == MatchStatus.live))
              else
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Container(
                    color: Colors.black,
                    alignment: Alignment.center,
                    child: Text(
                      match.status == MatchStatus.scheduled
                          ? 'Yayın maç saatinde başlayacak'
                          : 'Bu maç için video yok',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              MatchTile(match: match, league: league),
              StreamBuilder<List<MatchEvent>>(
                stream: _events,
                builder: (context, es) {
                  final events = es.data ?? const [];
                  if (events.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Henüz önemli an yok.'),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text('Maç özeti', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      for (final e in events) _EventTile(
                        event: e,
                        league: league,
                        match: match,
                        onPlay: (e.videoOffset != null && _player != null)
                            ? () => _player!.seekTo(seconds: (e.videoOffset! - 10).clamp(0, 1 << 30).toDouble(), allowSeekAhead: true)
                            : null,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.league, required this.match, this.onPlay});
  final MatchEvent event;
  final LeagueSnapshot league;
  final Match match;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final team = switch (event.teamSide) {
      'home' => league.teamName(match.homeTeamId),
      'away' => league.teamName(match.awayTeamId),
      _ => null,
    };
    final (icon, label) = switch (event.type) {
      EventType.goal => (Icons.sports_soccer, 'Gol'),
      EventType.yellow => (Icons.square, 'Sarı kart'),
      EventType.red => (Icons.square, 'Kırmızı kart'),
      EventType.highlight => (Icons.star, 'Önemli an'),
    };
    final color = switch (event.type) {
      EventType.yellow => Colors.amber,
      EventType.red => Colors.red,
      _ => null,
    };
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text([label, if (event.playerName != null) event.playerName!, if (team != null) '($team)'].join(' ')),
      subtitle: event.minute == null ? null : Text("${event.minute}'"),
      trailing: onPlay == null ? null : IconButton(icon: const Icon(Icons.play_circle), tooltip: 'Videoda izle', onPressed: onPlay),
    );
  }
}
