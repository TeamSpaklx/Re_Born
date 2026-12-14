import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthException,
        AuthResponse,
        AuthRetryableFetchException,
        GoTrueClient,
        SupabaseClient,
        User;

import '../models/auth_user.dart';
import 'auth_repository.dart';

/// The small Auth surface used by [SupabaseAuthRepository].
/// Keeping this seam separate makes repository tests independent of the network.
abstract interface class SupabaseAuthGateway {
  User? get currentUser;

  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  });

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Adapter for the SDK client used by the real app.
class SupabaseAuthClientGateway implements SupabaseAuthGateway {
  SupabaseAuthClientGateway(SupabaseClient client) : _auth = client.auth;

  final GoTrueClient _auth;

  @override
  User? get currentUser => _auth.currentUser;

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) => _auth.signInWithPassword(email: email, password: password);

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) => _auth.signUp(email: email, password: password);

  @override
  Future<void> signOut() => _auth.signOut();
}

/// Supabase Auth implementation of the existing [AuthRepository] contract.
///
/// This class does not persist passwords. Supabase owns credentials and
/// sessions. A sign-up response without a session is deliberately rejected as
/// email confirmation required instead of pretending that the user is logged
/// in.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(SupabaseClient client)
      : this.fromGateway(SupabaseAuthClientGateway(client));

  SupabaseAuthRepository.fromGateway(SupabaseAuthGateway gateway)
      : _gateway = gateway;

  final SupabaseAuthGateway _gateway;

  @override
  AuthUser? get currentUser => _toAuthUser(_gateway.currentUser);

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _gateway.signInWithPassword(
        email: _normalizeEmail(email),
        password: password,
      );
      return _requireSessionUser(response);
    } catch (error) {
      throw _toFailure(error);
    }
  }

  @override
  Future<AuthUser> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _gateway.signUp(
        email: _normalizeEmail(email),
        password: password,
      );
      // Supabase returns a user without a session when email confirmation is
      // required. This is not a successful signed-in state.
      if (response.session == null) {
        throw const AuthFailure(AuthFailureType.emailConfirmationRequired);
      }
      return _requireUser(response.user);
    } catch (error) {
      throw _toFailure(error);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _gateway.signOut();
    } catch (error) {
      throw _toFailure(error);
    }
  }

  @override
  Future<void> deleteAccount({required String password}) async {
    // Supabase Auth user deletion requires a trusted server/service-role
    // operation. The Flutter client must not attempt it with a publishable key.
    throw const AuthFailure(AuthFailureType.unknown);
  }

  static String _normalizeEmail(String email) => email.trim().toLowerCase();

  static AuthUser _requireSessionUser(AuthResponse response) {
    if (response.session == null) {
      throw const AuthFailure(AuthFailureType.emailConfirmationRequired);
    }
    return _requireUser(response.user);
  }

  static AuthUser _requireUser(User? user) {
    final email = user?.email;
    if (email == null || email.isEmpty) {
      throw const AuthFailure(AuthFailureType.unknown);
    }
    return AuthUser(email: email);
  }

  static AuthUser? _toAuthUser(User? user) {
    final email = user?.email;
    return email == null || email.isEmpty ? null : AuthUser(email: email);
  }

  static AuthFailure _toFailure(Object error) {
    if (error is AuthFailure) return error;
    if (error is TimeoutException || error is AuthRetryableFetchException) {
      return const AuthFailure(AuthFailureType.network);
    }
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (message.contains('already') && message.contains('registered')) {
        return const AuthFailure(AuthFailureType.emailTaken);
      }
      if (message.contains('invalid login credentials') ||
          message.contains('invalid password')) {
        return const AuthFailure(AuthFailureType.invalidCredentials);
      }
      return const AuthFailure(AuthFailureType.unknown);
    }
    return const AuthFailure(AuthFailureType.unknown);
  }
}
