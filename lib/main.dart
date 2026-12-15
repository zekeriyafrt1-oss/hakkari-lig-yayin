import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/league_repository.dart';
import 'screens/home_screen.dart';

late final LeagueRepository repo;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  if (AppConfig.hasBackend) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
    repo = SupabaseLeagueRepository();
  } else {
    repo = DemoLeagueRepository();
  }
  runApp(const HakkariLigApp());
}

class HakkariLigApp extends StatelessWidget {
  const HakkariLigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.leagueName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B7F3B)),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
