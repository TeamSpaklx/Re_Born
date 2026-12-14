import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthException,
        AuthResponse,
        AuthRetryableFetchException,
        FunctionException,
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
    Map<String, dynamic>? data,
  });

  Future<void> signOut();

  /// `delete-account` 함수 호출. 실패하면 [FunctionException].
  Future<void> deleteAccount(String password);
}

/// Adapter for the SDK client used by the real app.
class SupabaseAuthClientGateway implements SupabaseAuthGateway {
  SupabaseAuthClientGateway(this._client) : _auth = _client.auth;

  final SupabaseClient _client;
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
    Map<String, dynamic>? data,
  }) => _auth.signUp(email: email, password: password, data: data);

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount(String password) async {
    await _client.functions.invoke(
      'delete-account',
      body: {'password': password},
    );
  }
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
    String? nickname,
  }) async {
    try {
      final response = await _gateway.signUp(
        email: _normalizeEmail(email),
        password: password,
        data: nickname == null ? null : {'nickname': nickname.trim()},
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
    // 계정 삭제는 관리자 권한이 필요해 앱이 직접 하지 않고 `delete-account` 함수가 한다.
    try {
      await _gateway.deleteAccount(password);
    } on FunctionException catch (error) {
      throw AuthFailure(
        error.status == 403
            ? AuthFailureType.invalidCredentials
            : AuthFailureType.unknown,
      );
    } catch (_) {
      // 함수의 응답을 받지 못한 경우(연결 끊김·시간 초과).
      throw const AuthFailure(AuthFailureType.network);
    }
    // 계정은 이미 지워졌다. 기기의 로그인 정보는 SDK가 먼저 지우므로 요청 실패는 무시한다.
    try {
      await _gateway.signOut();
    } catch (_) {}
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
