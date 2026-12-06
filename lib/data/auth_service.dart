import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

/// Login, daftar, dan logout lewat Supabase Auth (email/password dan Google OAuth).
class AuthService {
  AuthService._();

  /// Deep link callback untuk Android dan iOS setelah login Google di browser.
  static const oauthRedirectUrl = 'com.example.wearwhat://login-callback';

  static bool _awaitingOAuth = false;
  static bool _handlingEmailAuth = false;

  static bool get isLoggedIn =>
      SupabaseConfig.isConfigured && supabase.auth.currentSession != null;

  static String get userId => supabase.auth.currentUser!.id;

  /// Nama tampilan dari metadata akun (misalnya dari profil Google), kalau ada.
  static String? get displayName {
    if (!isLoggedIn) return null;
    final meta = supabase.auth.currentUser?.userMetadata;
    final raw = (meta?['full_name'] ?? meta?['name']) as String?;
    final trimmed = raw?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// Stream perubahan status auth Supabase (kosong saat env.json belum diisi).
  static Stream<AuthState> get onAuthStateChange => SupabaseConfig.isConfigured
      ? supabase.auth.onAuthStateChange
      : const Stream<AuthState>.empty();

  /// True saat login/signup email sedang berjalan supaya listener OAuth tidak
  /// ikut melakukan navigasi ganda.
  static bool get isHandlingEmailAuth => _handlingEmailAuth;

  /// Mengambil dan mereset penanda bahwa user baru saja memulai OAuth Google.
  static bool consumePendingOAuth() {
    final pending = _awaitingOAuth;
    _awaitingOAuth = false;
    return pending;
  }

  /// Mengembalikan pesan error untuk ditampilkan, atau null kalau berhasil.
  static Future<String?> signIn(String email, String password) => _run(
    () => supabase.auth.signInWithPassword(email: email, password: password),
  );

  /// Mengembalikan pesan error, atau null kalau berhasil dan sudah login.
  /// Kalau project Supabase mewajibkan konfirmasi email, user belum login
  /// setelah daftar, jadi kita minta dia cek email dulu.
  static Future<String?> signUp(String email, String password) async {
    final error = await _run(
      () => supabase.auth.signUp(email: email, password: password),
    );
    if (error != null) return error;
    if (supabase.auth.currentSession == null) {
      return 'Check your email to confirm your account, then log in.';
    }
    return null;
  }

  /// Membuka alur Google OAuth lewat Supabase Auth.
  /// Mengembalikan pesan error jika gagal membuka browser/Supabase, atau null
  /// jika halaman login Google berhasil diluncurkan.
  static Future<String?> signInWithGoogle() async {
    if (!SupabaseConfig.isConfigured) {
      return 'Supabase is not set up. Run the app with env.json.';
    }
    _awaitingOAuth = true;
    try {
      final launched = await supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? '${Uri.base.origin}/' : oauthRedirectUrl,
        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
      );
      if (!launched) {
        _awaitingOAuth = false;
        return 'Could not open Google sign-in.';
      }
      return null;
    } on AuthException catch (e) {
      _awaitingOAuth = false;
      return e.message;
    } catch (_) {
      _awaitingOAuth = false;
      return 'Could not reach the server. Check your connection.';
    }
  }

  static Future<void> signOut() async {
    _awaitingOAuth = false;
    if (SupabaseConfig.isConfigured) await supabase.auth.signOut();
  }

  static Future<String?> _run(Future<AuthResponse> Function() call) async {
    if (!SupabaseConfig.isConfigured) {
      return 'Supabase is not set up. Run the app with env.json.';
    }
    _handlingEmailAuth = true;
    try {
      await call();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not reach the server. Check your connection.';
    } finally {
      _handlingEmailAuth = false;
    }
  }
}
