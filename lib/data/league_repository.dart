import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';

/// Uygulamanın veri katmanı. Supabase ya da demo veriyle çalışır.
abstract class LeagueRepository {
  Stream<LeagueSnapshot> watchLeague();
  Stream<List<MatchEvent>> watchEvents(int matchId);

  bool get isSignedIn;
  Future<void> signIn(String email, String password);
  Future<void> signOut();

  Future<void> updateMatch(Match match);
  Future<void> addEvent({
    required int matchId,
    required EventType type,
    String? teamSide,
    int? minute,
    String? playerName,
    int? videoOffset,
  });
  Future<void> deleteEvent(int eventId);
}

Map<String, dynamic> _matchUpdate(Match m) => {
      'status': statusName(m.status),
      'home_score': m.homeScore,
      'away_score': m.awayScore,
      'youtube_video_id': m.youtubeVideoId,
      'stream_started_at': m.streamStartedAt?.toUtc().toIso8601String(),
    };

class SupabaseLeagueRepository implements LeagueRepository {
  SupabaseClient get _db => Supabase.instance.client;

  @override
  Stream<LeagueSnapshot> watchLeague() {
    late StreamController<LeagueSnapshot> controller;
    StreamSubscription<List<Map<String, dynamic>>>? teamSub, matchSub;
    var teams = <int, Team>{};
    var matches = <Match>[];

    void emit() =>
        controller.add(LeagueSnapshot(teams: teams, matches: matches));

    controller = StreamController<LeagueSnapshot>(
      onListen: () {
        teamSub = _db.from('teams').stream(primaryKey: ['id']).listen((rows) {
          teams = {for (final r in rows) (r['id'] as num).toInt(): Team.fromJson(r)};
          emit();
        }, onError: controller.addError);
        matchSub = _db
            .from('matches')
            .stream(primaryKey: ['id'])
            .order('kickoff_at', ascending: true)
            .listen((rows) {
          matches = rows.map(Match.fromJson).toList();
          emit();
        }, onError: controller.addError);
      },
      onCancel: () async {
        await teamSub?.cancel();
        await matchSub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Stream<List<MatchEvent>> watchEvents(int matchId) => _db
      .from('match_events')
      .stream(primaryKey: ['id'])
      .eq('match_id', matchId)
      .order('created_at', ascending: true)
      .map((rows) => rows.map(MatchEvent.fromJson).toList());

  @override
  bool get isSignedIn => _db.auth.currentSession != null;

  @override
  Future<void> signIn(String email, String password) =>
      _db.auth.signInWithPassword(email: email, password: password);

  @override
  Future<void> signOut() => _db.auth.signOut();

  @override
  Future<void> updateMatch(Match match) =>
      _db.from('matches').update(_matchUpdate(match)).eq('id', match.id);

  @override
  Future<void> addEvent({
    required int matchId,
    required EventType type,
    String? teamSide,
    int? minute,
    String? playerName,
    int? videoOffset,
  }) =>
      _db.from('match_events').insert({
        'match_id': matchId,
        'type': type.name,
        'team_side': teamSide,
        'minute': minute,
        'player_name': playerName,
        'video_offset': videoOffset,
      });

  @override
  Future<void> deleteEvent(int eventId) =>
      _db.from('match_events').delete().eq('id', eventId);
}

/// Sunucu kurulmadan uygulamayı denemek için bellekte örnek veri.
class DemoLeagueRepository implements LeagueRepository {
  DemoLeagueRepository() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _teams = {
      1: const Team(id: 1, name: 'Hakkari Gençlik', shortName: 'HGS'),
      2: const Team(id: 2, name: 'Yüksekova Spor', shortName: 'YKS'),
      3: const Team(id: 3, name: 'Şemdinli Spor', shortName: 'ŞMD'),
      4: const Team(id: 4, name: 'Çukurca Spor', shortName: 'ÇKR'),
    };
    _matches = [
      Match(id: 1, week: 1, homeTeamId: 1, awayTeamId: 2, kickoffAt: today.subtract(const Duration(days: 7, hours: -14)), venue: 'Hakkari Şehir Stadı', status: MatchStatus.finished, homeScore: 2, awayScore: 1),
      Match(id: 2, week: 1, homeTeamId: 3, awayTeamId: 4, kickoffAt: today.subtract(const Duration(days: 7, hours: -16)), venue: 'Şemdinli Sahası', status: MatchStatus.finished, homeScore: 0, awayScore: 0),
      Match(id: 3, week: 2, homeTeamId: 2, awayTeamId: 3, kickoffAt: today.add(const Duration(hours: 14)), venue: 'Yüksekova Sahası', status: MatchStatus.live, homeScore: 1, awayScore: 0),
      Match(id: 4, week: 2, homeTeamId: 4, awayTeamId: 1, kickoffAt: today.add(const Duration(hours: 16)), venue: 'Çukurca Sahası'),
      Match(id: 5, week: 3, homeTeamId: 1, awayTeamId: 3, kickoffAt: today.add(const Duration(days: 7, hours: 14)), venue: 'Hakkari Şehir Stadı'),
      Match(id: 6, week: 3, homeTeamId: 2, awayTeamId: 4, kickoffAt: today.add(const Duration(days: 7, hours: 16)), venue: 'Yüksekova Sahası'),
    ];
    _events = [
      const MatchEvent(id: 1, matchId: 1, type: EventType.goal, teamSide: 'home', minute: 12, playerName: 'Ahmet'),
      const MatchEvent(id: 2, matchId: 1, type: EventType.goal, teamSide: 'away', minute: 40, playerName: 'Mehmet'),
      const MatchEvent(id: 3, matchId: 1, type: EventType.goal, teamSide: 'home', minute: 77, playerName: 'Hasan'),
      const MatchEvent(id: 4, matchId: 3, type: EventType.goal, teamSide: 'home', minute: 23, playerName: 'Ali'),
    ];
  }

  late Map<int, Team> _teams;
  late List<Match> _matches;
  late List<MatchEvent> _events;
  var _nextEventId = 100;
  var _signedIn = false;
  final _league = StreamController<LeagueSnapshot>.broadcast();
  final _eventsCtl = StreamController<void>.broadcast();

  LeagueSnapshot get _snapshot =>
      LeagueSnapshot(teams: _teams, matches: List.unmodifiable(_matches));

  @override
  Stream<LeagueSnapshot> watchLeague() async* {
    yield _snapshot;
    yield* _league.stream;
  }

  @override
  Stream<List<MatchEvent>> watchEvents(int matchId) async* {
    List<MatchEvent> current() =>
        _events.where((e) => e.matchId == matchId).toList();
    yield current();
    yield* _eventsCtl.stream.map((_) => current());
  }

  @override
  bool get isSignedIn => _signedIn;

  @override
  Future<void> signIn(String email, String password) async => _signedIn = true;

  @override
  Future<void> signOut() async => _signedIn = false;

  @override
  Future<void> updateMatch(Match match) async {
    _matches = [for (final m in _matches) m.id == match.id ? match : m];
    _league.add(_snapshot);
  }

  @override
  Future<void> addEvent({
    required int matchId,
    required EventType type,
    String? teamSide,
    int? minute,
    String? playerName,
    int? videoOffset,
  }) async {
    _events.add(MatchEvent(
      id: _nextEventId++,
      matchId: matchId,
      type: type,
      teamSide: teamSide,
      minute: minute,
      playerName: playerName,
      videoOffset: videoOffset,
    ));
    _eventsCtl.add(null);
  }

  @override
  Future<void> deleteEvent(int eventId) async {
    _events.removeWhere((e) => e.id == eventId);
    _eventsCtl.add(null);
  }
}
