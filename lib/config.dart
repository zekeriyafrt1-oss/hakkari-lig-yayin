/// Uygulama ayarları. Derlerken şöyle verilir:
/// flutter build apk --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
/// Değerler boşsa uygulama örnek verilerle "demo modunda" çalışır.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get hasBackend =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static const leagueName = 'Hakkari Amatör Lig';
}
