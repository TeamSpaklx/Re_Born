import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gotrue/gotrue.dart';
import 'package:reborn_app/features/auth/data/supabase_auth_repository.dart';
import 'package:reborn_app/features/auth/models/auth_user.dart';

User _user(String email) => User.fromJson({
      'id': 'user-1',
      'aud': 'authenticated',
      'email': email,
      'created_at': '2026-01-01T00:00:00.000Z',
    })!;

AuthResponse _response(String email, {required bool session}) {
  final user = _user(email);
  return AuthResponse(
    user: user,
    session: session
        ? Session(
            accessToken: 'access-token',
            refreshToken: 'refresh-token',
            tokenType: 'bearer',
            user: user,
          )
        : null,
  );
}

class _FakeGateway implements SupabaseAuthGateway {
  User? currentUserValue;
  AuthResponse? signInResponse;
  AuthResponse? signUpResponse;
  Object? signInError;
  Object? signUpError;
  Object? signOutError;
  String? signInEmail;
  String? signUpEmail;
  var signOutCalls = 0;

  @override
  User? get currentUser => currentUserValue;

  @override
  Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    signInEmail = email;
    if (signInError != null) throw signInError!;
    return signInResponse!;
  }

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    signUpEmail = email;
    if (signUpError != null) throw signUpError!;
    return signUpResponse!;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    if (signOutError != null) throw signOutError!;
  }
}

void main() {
  group('SupabaseAuthRepository', () {
    test('maps the current Supabase user', () {
      final gateway = _FakeGateway()..currentUserValue = _user('me@example.com');
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      expect(repository.currentUser?.email, 'me@example.com');
    });

    test('signs in and normalizes the email', () async {
      final gateway = _FakeGateway()
        ..signInResponse = _response('me@example.com', session: true);
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      final user = await repository.signIn(
        email: '  ME@EXAMPLE.COM ',
        password: 'password',
      );

      expect(user.email, 'me@example.com');
      expect(gateway.signInEmail, 'me@example.com');
    });

    test('maps invalid credentials to AuthFailure', () async {
      final gateway = _FakeGateway()
        ..signInError = const AuthException('Invalid login credentials');
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      await expectLater(
        repository.signIn(email: 'me@example.com', password: 'wrong'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.type,
            'type',
            AuthFailureType.invalidCredentials,
          ),
        ),
      );
    });

    test('signs up when Supabase returns a session', () async {
      final gateway = _FakeGateway()
        ..signUpResponse = _response('new@example.com', session: true);
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      final user = await repository.signUp(
        email: ' NEW@EXAMPLE.COM ',
        password: 'password',
      );

      expect(user.email, 'new@example.com');
      expect(gateway.signUpEmail, 'new@example.com');
    });

    test('does not treat email confirmation as a signed-in success', () async {
      final gateway = _FakeGateway()
        ..signUpResponse = _response('new@example.com', session: false);
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      await expectLater(
        repository.signUp(email: 'new@example.com', password: 'password'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.type,
            'type',
            AuthFailureType.emailConfirmationRequired,
          ),
        ),
      );
    });

    test('maps an already registered email', () async {
      final gateway = _FakeGateway()
        ..signUpError = const AuthException('User already registered');
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      await expectLater(
        repository.signUp(email: 'new@example.com', password: 'password'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.type,
            'type',
            AuthFailureType.emailTaken,
          ),
        ),
      );
    });

    test('signs out through Supabase', () async {
      final gateway = _FakeGateway();
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      await repository.signOut();

      expect(gateway.signOutCalls, 1);
    });

    test('maps a timeout to a network failure', () async {
      final gateway = _FakeGateway()..signInError = TimeoutException('timeout');
      final repository = SupabaseAuthRepository.fromGateway(gateway);

      await expectLater(
        repository.signIn(email: 'me@example.com', password: 'password'),
        throwsA(
          isA<AuthFailure>().having(
            (failure) => failure.type,
            'type',
            AuthFailureType.network,
          ),
        ),
      );
    });

    test('does not attempt client-side account deletion', () async {
      final repository = SupabaseAuthRepository.fromGateway(_FakeGateway());

      await expectLater(
        repository.deleteAccount(password: 'password'),
        throwsA(isA<AuthFailure>()),
      );
    });
  });
}
