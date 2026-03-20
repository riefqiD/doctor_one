import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/doctor_service.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  /// Performs Google Sign-In and authenticates with Supabase
  Future<void> signInWithGoogle() async {
    if (kIsWeb) {
      final redirectTo = Uri.base.origin;
      await _supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        scopes: 'email profile',
      );
      return;
    }

    final webClientId = dotenv.env['GOOGLE_WEB_CLIENT_ID']!;
    final iosClientId = dotenv.env['GOOGLE_IOS_CLIENT_ID']!;

    final googleSignIn = GoogleSignIn(
      clientId: _resolveClientId(webClientId, iosClientId),
      serverClientId: kIsWeb ? null : webClientId,
      scopes: ['email', 'profile', 'openid'],
    );

    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) {
      throw const AuthException('Sign in aborted by user');
    }

    var googleAuth = await googleUser.authentication;
    var accessToken = googleAuth.accessToken;
    var idToken = googleAuth.idToken;

    if (idToken == null || idToken.isEmpty) {
      await googleSignIn.disconnect();
      final retryUser = await googleSignIn.signIn();
      if (retryUser == null) {
        throw const AuthException('Sign in aborted by user');
      }
      googleAuth = await retryUser.authentication;
      accessToken = googleAuth.accessToken;
      idToken = googleAuth.idToken;
    }

    if (idToken == null || idToken.isEmpty) {
      throw const AuthException(
        'Google sign-in succeeded but no ID token was returned. '
        'Check Google OAuth config (Web Client ID, package name, and SHA-1).',
      );
    }

    final authResponse = await _supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );

    await _doctorService.ensureDoctorProfile(user: authResponse.user);
  }

  /// Logs the user out locally and remotely
  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await _supabase.auth.signOut();
  }

  String? _resolveClientId(String webClientId, String iosClientId) {
    if (kIsWeb) return webClientId;
    if (defaultTargetPlatform == TargetPlatform.iOS) return iosClientId;
    if (defaultTargetPlatform == TargetPlatform.macOS) return iosClientId;
    return null;
  }
}
