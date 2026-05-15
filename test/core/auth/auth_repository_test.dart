import 'package:email_automation/core/auth/auth_repository.dart';
import 'package:email_automation/core/auth/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';

class _MockGoogleSignIn extends Mock implements GoogleSignIn {}

class _MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}

class _MockGoogleSignInAuthentication extends Mock
    implements GoogleSignInAuthentication {}

class _MockTokenStore extends Mock implements TokenStore {}

class _MockHttpClient extends Mock implements http.Client {}

class _FakeUri extends Fake implements Uri {}

void main() {
  setUpAll(() => registerFallbackValue(_FakeUri()));

  late _MockGoogleSignIn google;
  late _MockTokenStore tokens;
  late _MockHttpClient client;
  late AuthRepository repo;

  setUp(() {
    google = _MockGoogleSignIn();
    tokens = _MockTokenStore();
    client = _MockHttpClient();
    repo = AuthRepository(googleSignIn: google, tokenStore: tokens, httpClient: client);
    when(() => tokens.writeAccessToken(any())).thenAnswer((_) async {});
    when(() => tokens.writeIdToken(any())).thenAnswer((_) async {});
    when(() => tokens.clear()).thenAnswer((_) async {});
  });

  tearDown(() => repo.dispose());

  test('bootstrap with no session emits signedOut', () async {
    when(() => google.signInSilently(suppressErrors: true)).thenAnswer((_) async => null);
    final s = await repo.bootstrap();
    expect(s.status, AuthStatus.signedOut);
  });

  test('bootstrap with cached session emits signedIn and persists tokens', () async {
    final account = _MockGoogleSignInAccount();
    final auth = _MockGoogleSignInAuthentication();
    when(() => account.email).thenReturn('user@example.com');
    when(() => account.displayName).thenReturn('User');
    when(() => account.photoUrl).thenReturn(null);
    when(() => account.authentication).thenAnswer((_) async => auth);
    when(() => auth.accessToken).thenReturn('access');
    when(() => auth.idToken).thenReturn('id');
    when(() => google.signInSilently(suppressErrors: true)).thenAnswer((_) async => account);

    final s = await repo.bootstrap();
    expect(s.status, AuthStatus.signedIn);
    expect(s.email, 'user@example.com');
    verify(() => tokens.writeAccessToken('access')).called(1);
    verify(() => tokens.writeIdToken('id')).called(1);
  });

  test('signIn cancellation emits signedOut and writes nothing', () async {
    when(() => google.signIn()).thenAnswer((_) async => null);
    final s = await repo.signIn();
    expect(s.status, AuthStatus.signedOut);
    verifyNever(() => tokens.writeAccessToken(any()));
  });

  test('signOut revokes upstream and clears local tokens', () async {
    when(() => tokens.readAccessToken()).thenAnswer((_) async => 'access');
    when(() => client.post(any())).thenAnswer((_) async => http.Response('', 200));
    when(() => google.disconnect()).thenAnswer((_) async => null);
    when(() => google.signOut()).thenAnswer((_) async => null);

    await repo.signOut();
    verify(() => client.post(any(that: predicate<Uri>((u) => u.toString().contains('revoke'))))).called(1);
    verify(() => tokens.clear()).called(1);
  });
}
