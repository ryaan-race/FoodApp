import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

class Customer {
  const Customer({required this.name, required this.email});

  final String name;
  final String email;
}

/// The signed-in customer, or null when signed out.
final customerProvider = StreamProvider<Customer?>((ref) {
  if (!Config.isConnected) return Stream.value(null);
  return Supabase.instance.client.auth.onAuthStateChange.map((state) {
    final user = state.session?.user;
    if (user == null) return null;
    return Customer(name: user.userMetadata?['full_name'] as String? ?? '', email: user.email ?? '');
  });
});

final accountServiceProvider = Provider((ref) => AccountService());

class AccountService {
  bool _initialized = false;

  Future<GoogleSignIn> _google() async {
    final google = GoogleSignIn.instance;
    if (!_initialized) {
      await google.initialize(serverClientId: Config.googleWebClientId);
      _initialized = true;
    }
    return google;
  }

  /// Returns false when the customer closed the Google window.
  Future<bool> signIn() async {
    final google = await _google();
    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('Google returned no ID token');
    await Supabase.instance.client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
    return true;
  }

  /// Creates an account with an email and password. Returns true when the
  /// customer is signed in right away, or false when the project still needs
  /// them to confirm their email first.
  Future<bool> signUpWithEmail({required String name, required String email, required String password}) async {
    final res = await Supabase.instance.client.auth.signUp(email: email, password: password, data: {'full_name': name});
    return res.session != null;
  }

  Future<void> signInWithEmail({required String email, required String password}) async {
    await Supabase.instance.client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signOut() async {
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    // Lets the customer choose a different Google account next time.
    if (Config.hasGoogleSignIn) {
      try {
        await (await _google()).signOut();
      } catch (_) {
        // Google was never used this session; nothing to sign out of.
      }
    }
  }
}
