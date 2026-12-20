/// Konfiguration per `--dart-define`, mit den Werten des INDIZIO-Projekts als
/// Standard. Der Publishable Key ist öffentlich und darf in der App stehen;
/// den Zugriff regeln die RLS-Policies in der Datenbank.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://hxuawajebapduxwmgbjh.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_hoeytjs_FyOUezD3TXKYLg_Gwoq1fBX',
  );

  /// Basis-URL für QR-Codes, z. B. `https://indizio.example.com`.
  /// Ist sie gesetzt, enthält der QR-Code `<basis>/i/<CODE>`, sodass auch
  /// eine normale Handy-Kamera die Web-Version öffnet. Sonst `INDIZIO:<CODE>`.
  static const publicBaseUrl = String.fromEnvironment('PUBLIC_BASE_URL');
}
