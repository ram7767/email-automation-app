import 'dart:async';

import 'package:email_automation/core/auth/token_store.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

class AuthState {
  const AuthState._({required this.status, this.email, this.displayName, this.photoUrl});

  factory AuthState.unknown() => const AuthState._(status: AuthStatus.unknown);
  factory AuthState.signedOut() => const AuthState._(status: AuthStatus.signedOut);
  factory AuthState.signedIn({required String email, String? name, String? photoUrl}) =>
      AuthState._(status: AuthStatus.signedIn, email: email, displayName: name, photoUrl: photoUrl);

  final AuthStatus status;
  final String? email;
  final String? displayName;
  final String? photoUrl;

  bool get isSignedIn => status == AuthStatus.signedIn;
}

enum AuthStatus { unknown, signedOut, signedIn }

class AuthRepository {
  AuthRepository({GoogleSignIn? googleSignIn, TokenStore? tokenStore, http.Client? httpClient})
      : _google = googleSignIn ??
            GoogleSignIn(
              scopes: const [
                'openid',
                'email',
                'profile',
                'https://www.googleapis.com/auth/drive.file',
                'https://www.googleapis.com/auth/gmail.send',
              ],
            ),
        _tokens = tokenStore ?? SecureTokenStore(),
        _http = httpClient ?? http.Client();

  final GoogleSignIn _google;
  final TokenStore _tokens;
  final http.Client _http;

  final _controller = StreamController<AuthState>.broadcast();
  AuthState _last = AuthState.unknown();

  Stream<AuthState> watch() async* {
    yield _last;
    yield* _controller.stream;
  }

  Future<AuthState> bootstrap() async {
    final account = await _google.signInSilently(suppressErrors: true);
    if (account == null) return _emit(AuthState.signedOut());
    final auth = await account.authentication;
    if (auth.accessToken != null) await _tokens.writeAccessToken(auth.accessToken!);
    if (auth.idToken != null) await _tokens.writeIdToken(auth.idToken!);
    return _emit(AuthState.signedIn(
      email: account.email,
      name: account.displayName,
      photoUrl: account.photoUrl,
    ));
  }

  Future<AuthState> signIn() async {
    final account = await _google.signIn();
    if (account == null) return _emit(AuthState.signedOut());
    final auth = await account.authentication;
    if (auth.accessToken != null) await _tokens.writeAccessToken(auth.accessToken!);
    if (auth.idToken != null) await _tokens.writeIdToken(auth.idToken!);
    return _emit(AuthState.signedIn(
      email: account.email,
      name: account.displayName,
      photoUrl: account.photoUrl,
    ));
  }

  Future<void> signOut() async {
    final token = await _tokens.readAccessToken();
    if (token != null) {
      try {
        await _http.post(Uri.parse('https://oauth2.googleapis.com/revoke?token=$token'));
      } on Exception catch (_) {
        // Local clear is what matters.
      }
    }
    await _google.disconnect().catchError((Object _) async => null);
    await _google.signOut().catchError((Object _) async => null);
    await _tokens.clear();
    _emit(AuthState.signedOut());
  }

  Future<String?> currentAccessToken() => _tokens.readAccessToken();

  AuthState _emit(AuthState state) {
    _last = state;
    _controller.add(state);
    return state;
  }

  void dispose() => _controller.close();
}
