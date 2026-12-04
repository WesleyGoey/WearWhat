/// Konfigurasi AI untuk tahap pengembangan.
class AiConfig {
  AiConfig._();

  // shortcut: kunci Gemini sementara dibaca dari env.json untuk tahap dev;
  // pindah ke Supabase Edge Function di Part 6.
  static const geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const geminiModel = 'gemini-3.1-flash-lite';
  static const geminiFallbackModels = [
    'gemini-3.1-flash-lite',
    'gemini-3.7-flash',
    'gemini-3.5-flash',
  ];

  static bool get isGeminiConfigured => geminiApiKey.isNotEmpty;
}
