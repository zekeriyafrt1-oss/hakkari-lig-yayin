import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';

class MatchTile extends StatelessWidget {
  const MatchTile({super.key, required this.match, required this.league, this.onTap});

  final Match match;
  final LeagueSnapshot league;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showScore = match.status != MatchStatus.scheduled;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (match.status == MatchStatus.live) const LiveBadge(),
                  if (match.status == MatchStatus.live) const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${DateFormat('d MMMM EEEE, HH:mm', 'tr_TR').format(match.kickoffAt)}'
                      '${match.venue == null ? '' : ' · ${match.venue}'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(league.teamName(match.homeTeamId),
                        style: theme.textTheme.titleMedium, textAlign: TextAlign.end),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      showScore ? '${match.homeScore} - ${match.awayScore}' : 'vs',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    child: Text(league.teamName(match.awayTeamId),
                        style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(4)),
      child: const Text('CANLI',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}
