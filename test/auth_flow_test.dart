import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/services/auth_service.dart';

import 'fakes.dart';

Future<void> pumpApp(WidgetTester tester, FakeAuth auth) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SafelyGoApp(services: buildServices(auth: auth)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed out: shows the login screen with everything from PLAN.md', (tester) async {
    await pumpApp(tester, FakeAuth());
    expect(find.text('SafelyGo'), findsOneWidget);
    expect(find.text('Continue with student email'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
    expect(find.text('Terms'), findsOneWidget);
  });

  testWidgets('empty login shows errors and does not call the server', (tester) async {
    final auth = FakeAuth();
    await pumpApp(tester, auth);
    await tester.tap(find.text('Continue with student email'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('wrong password shows the message and stays on login', (tester) async {
    final auth = FakeAuth()..signInError = const FriendlyException('Wrong email or password.');
    await pumpApp(tester, auth);
    await tester.enterText(find.widgetWithText(TextFormField, 'Student email'), 'alice@example.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'wrongpass1');
    await tester.tap(find.text('Continue with student email'));
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.text('Continue with student email'), findsOneWidget);
  });

  testWidgets('good login goes into the app; log out comes back to login', (tester) async {
    final auth = FakeAuth();
    await pumpApp(tester, auth);
    await tester.enterText(find.widgetWithText(TextFormField, 'Student email'), 'alice@example.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'rightpass1');
    await tester.tap(find.text('Continue with student email'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('signIn:alice@example.test'));
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Alice Adams'), findsOneWidget); // loaded from the profile
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('signOut'));
    expect(find.text('Continue with student email'), findsOneWidget);
  });

  testWidgets('already signed in at start goes straight into the app', (tester) async {
    await pumpApp(tester, FakeAuth(status: AuthStatus.signedIn));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Continue with student email'), findsNothing);
  });

  testWidgets('sign up checks the form, then creates the account', (tester) async {
    final auth = FakeAuth();
    await pumpApp(tester, auth);
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    // Too short a password and a mismatch are caught on the phone.
    await tester.enterText(find.widgetWithText(TextFormField, 'Your name'), 'Alice Adams');
    await tester.enterText(find.widgetWithText(TextFormField, 'Student email'), 'alice@example.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password (8+ characters)'), 'short');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm password'), 'different');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('The passwords do not match'), findsOneWidget);
    expect(auth.calls, isEmpty);

    await tester.enterText(find.widgetWithText(TextFormField, 'Password (8+ characters)'), 'goodpassword');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm password'), 'goodpassword');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('signUp:Alice Adams:alice@example.test'));
    expect(find.byType(NavigationBar), findsOneWidget); // in the app, sign-up screen gone
  });

  testWidgets('sign up with "Confirm email" on asks for the emailed code', (tester) async {
    final auth = FakeAuth()..signUpNeedsCode = true;
    await pumpApp(tester, auth);
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Your name'), 'Alice Adams');
    await tester.enterText(find.widgetWithText(TextFormField, 'Student email'), 'alice@example.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password (8+ characters)'), 'goodpassword');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm password'), 'goodpassword');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm your email'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('verifyCode:alice@example.test:123456:signUp'));
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('password reset: email -> code -> new password -> in the app', (tester) async {
    final auth = FakeAuth();
    await pumpApp(tester, auth);

    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'alice@example.test');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('sendRecoveryCode:alice@example.test'));
    expect(find.text('Enter reset code'), findsOneWidget);

    // A code that is too short is rejected on the phone.
    await tester.enterText(find.byType(TextField), '123');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the 6-digit code from the email.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '654321');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('verifyCode:alice@example.test:654321:recovery'));
    expect(find.text('Choose a new password'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'New password (8+ characters)'), 'brandnewpass');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm new password'), 'brandnewpass');
    await tester.tap(find.text('Save password'));
    await tester.pumpAndSettle();
    expect(auth.calls, contains('setNewPassword'));
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('a wrong reset code shows an error and stays on the code screen', (tester) async {
    final auth = FakeAuth()..codeError = const FriendlyException('That code is wrong or has expired.');
    await pumpApp(tester, auth);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'alice@example.test');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '000000');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('That code is wrong or has expired.'), findsOneWidget);
    expect(find.text('Enter reset code'), findsOneWidget);
  });

  testWidgets('during recovery a background "signed in" event does not skip the new password screen', (tester) async {
    final auth = FakeAuth();
    await pumpApp(tester, auth);
    auth.emit(AuthStatus.recovery);
    await tester.pumpAndSettle();
    expect(find.text('Choose a new password'), findsOneWidget);
    auth.emit(AuthStatus.signedIn); // e.g. a token refresh
    await tester.pumpAndSettle();
    expect(find.text('Choose a new password'), findsOneWidget);
  });

  testWidgets('privacy policy and terms open from the login screen', (tester) async {
    await pumpApp(tester, FakeAuth());
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('fictional school'), findsOneWidget);
  });

  testWidgets('config problem screen explains itself', (tester) async {
    await tester.pumpWidget(const ConfigProblemApp(problem: 'Use the publishable key.'));
    expect(find.text('SafelyGo cannot start'), findsOneWidget);
    expect(find.text('Use the publishable key.'), findsOneWidget);
  });
}
