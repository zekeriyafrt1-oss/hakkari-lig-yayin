enum MatchStatus { scheduled, live, finished }

MatchStatus parseStatus(String? s) => switch (s) {
      'live' => MatchStatus.live,
      'finished' => MatchStatus.finished,
      _ => MatchStatus.scheduled,
    };

String statusName(MatchStatus s) => switch (s) {
      MatchStatus.live => 'live',
      MatchStatus.finished => 'finished',
      MatchStatus.scheduled => 'scheduled',
    };

class Team {
  final int id;
  final String name;
  final String? shortName;
  final String? logoUrl;

  const Team({required this.id, required this.name, this.shortName, this.logoUrl});

  factory Team.fromJson(Map<String, dynamic> j) => Team(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String,
        shortName: j['short_name'] as String?,
        logoUrl: j['logo_url'] as String?,
      );
}

class Match {
  final int id;
  final int week;
  final int homeTeamId;
  final int awayTeamId;
  final DateTime kickoffAt;
  final String? venue;
  final MatchStatus status;
  final int homeScore;
  final int awayScore;
  final String? youtubeVideoId;
  final DateTime? streamStartedAt;

  const Match({
    required this.id,
    required this.week,
    required this.homeTeamId,
    required this.awayTeamId,
    required this.kickoffAt,
    this.venue,
    this.status = MatchStatus.scheduled,
    this.homeScore = 0,
    this.awayScore = 0,
    this.youtubeVideoId,
    this.streamStartedAt,
  });

  factory Match.fromJson(Map<String, dynamic> j) => Match(
        id: (j['id'] as num).toInt(),
        week: (j['week'] as num?)?.toInt() ?? 1,
        homeTeamId: (j['home_team_id'] as num).toInt(),
        awayTeamId: (j['away_team_id'] as num).toInt(),
        kickoffAt: DateTime.parse(j['kickoff_at'] as String).toLocal(),
        venue: j['venue'] as String?,
        status: parseStatus(j['status'] as String?),
        homeScore: (j['home_score'] as num?)?.toInt() ?? 0,
        awayScore: (j['away_score'] as num?)?.toInt() ?? 0,
        youtubeVideoId: j['youtube_video_id'] as String?,
        streamStartedAt: j['stream_started_at'] == null
            ? null
            : DateTime.parse(j['stream_started_at'] as String).toLocal(),
      );

  Match copyWith({
    MatchStatus? status,
    int? homeScore,
    int? awayScore,
    String? youtubeVideoId,
    DateTime? streamStartedAt,
  }) =>
      Match(
        id: id,
        week: week,
        homeTeamId: homeTeamId,
        awayTeamId: awayTeamId,
        kickoffAt: kickoffAt,
        venue: venue,
        status: status ?? this.status,
        homeScore: homeScore ?? this.homeScore,
        awayScore: awayScore ?? this.awayScore,
        youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
        streamStartedAt: streamStartedAt ?? this.streamStartedAt,
      );
}

enum EventType { goal, yellow, red, highlight }

class MatchEvent {
  final int id;
  final int matchId;
  final EventType type;
  final String? teamSide; // 'home' | 'away'
  final int? minute;
  final String? playerName;
  final int? videoOffset; // yayın başından saniye
  final String? note;

  const MatchEvent({
    required this.id,
    required this.matchId,
    required this.type,
    this.teamSide,
    this.minute,
    this.playerName,
    this.videoOffset,
    this.note,
  });

  factory MatchEvent.fromJson(Map<String, dynamic> j) => MatchEvent(
        id: (j['id'] as num).toInt(),
        matchId: (j['match_id'] as num).toInt(),
        type: EventType.values.byName(j['type'] as String),
        teamSide: j['team_side'] as String?,
        minute: (j['minute'] as num?)?.toInt(),
        playerName: j['player_name'] as String?,
        videoOffset: (j['video_offset'] as num?)?.toInt(),
        note: j['note'] as String?,
      );
}

class LeagueSnapshot {
  final Map<int, Team> teams;
  final List<Match> matches;

  const LeagueSnapshot({required this.teams, required this.matches});

  static const empty = LeagueSnapshot(teams: {}, matches: []);

  String teamName(int id) => teams[id]?.name ?? 'Takım $id';
}
