import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared helpers for the TC-CLIN-001 showcase integration tests.

const totpSecret = String.fromEnvironment('PATIENT_TOTP_SECRET');

Uint8List _base32Decode(String input) {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  final clean = input.toUpperCase().replaceAll(RegExp('[^A-Z2-7]'), '');
  var bits = 0;
  var value = 0;
  final bytes = <int>[];
  for (final ch in clean.split('')) {
    value = (value << 5) | alphabet.indexOf(ch);
    bits += 5;
    if (bits >= 8) {
      bytes.add((value >> (bits - 8)) & 0xff);
      bits -= 8;
    }
  }
  return Uint8List.fromList(bytes);
}

String generateTotp(String secret) {
  final key = _base32Decode(secret);
  final counter = DateTime.now().millisecondsSinceEpoch ~/ 1000 ~/ 30;
  final msg = ByteData(8)..setUint64(0, counter);
  final digest = Hmac(sha1, key).convert(msg.buffer.asUint8List()).bytes;
  final offset = digest[digest.length - 1] & 0x0f;
  final code = (((digest[offset] & 0x7f) << 24) |
          ((digest[offset + 1] & 0xff) << 16) |
          ((digest[offset + 2] & 0xff) << 8) |
          (digest[offset + 3] & 0xff)) %
      1000000;
  return code.toString().padLeft(6, '0');
}

/// Pump until [predicate] is true or [maxHalfSeconds] elapsed.
Future<bool> pumpUntil(WidgetTester tester, bool Function() predicate,
    {int maxHalfSeconds = 60}) async {
  for (int i = 0; i < maxHalfSeconds; i++) {
    await tester.pump(const Duration(milliseconds: 500));
    if (predicate()) return true;
  }
  return predicate();
}

/// Hold the current screen on camera for [halfSeconds] x 500ms.
Future<void> holdForCamera(WidgetTester tester, int halfSeconds) async {
  for (int i = 0; i < halfSeconds; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Patient login that ends on the home page. carol.white has new-device
/// sign-in APPROVAL MFA that cannot be satisfied on an unattended emulator
/// (needs a second already-approved device), so this uses the MFA-free
/// alice.johnson account for deterministic, unattended runs.
Future<void> loginAsCarol(WidgetTester tester) =>
    loginAsPatient(tester, 'alice.johnson@medime-test.com', 'password123');

/// Generic patient login. Ends on the home page.
///
/// Handles cold start (login form) AND warm start (cached session auto-logs in
/// straight to home — in which case the login form never appears and we just
/// wait for home to settle). If the account has TOTP MFA, pass
/// PATIENT_TOTP_SECRET; the device-approval gate cannot be satisfied here, so
/// prefer an MFA-free account (e.g. alice.johnson) for unattended recordings.
Future<void> loginAsPatient(
    WidgetTester tester, String email, String password) async {
  // Wait for either the login form (>=2 TextFields) or home to appear.
  await pumpUntil(
    tester,
    () =>
        find.byType(TextField).evaluate().length >= 2 ||
        find.text('Medical History').evaluate().isNotEmpty,
    maxHalfSeconds: 80,
  );

  // Warm start: already authenticated from a cached session — skip the form.
  if (find.text('Medical History').evaluate().isNotEmpty) {
    expect(find.text('Medical History'), findsOneWidget,
        reason: 'Home page must render after auto-login');
    await holdForCamera(tester, 3);
    return;
  }

  final fields = find.byType(TextField);
  expect(fields, findsAtLeastNWidgets(2),
      reason: 'Login screen must have email + password TextField');

  await tester.enterText(fields.first, email);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.enterText(fields.last, password);
  await tester.pump(const Duration(milliseconds: 600));

  // The sign-in CTA is a custom GradientButton (not an ElevatedButton); tap it
  // by its label text. ensureVisible guards against the soft keyboard pushing
  // it partly off-screen.
  await tester.ensureVisible(find.text('Sign In').last);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text('Sign In').last, warnIfMissed: false);

  // Wait for either home (no MFA) or the single OTP field.
  bool mfaShown = false;
  await pumpUntil(tester, () {
    if (find.text('Medical History').evaluate().isNotEmpty) return true;
    if (find.byType(TextField).evaluate().length == 1) {
      mfaShown = true;
      return true;
    }
    return false;
  }, maxHalfSeconds: 40);

  // TOTP MFA step. NOTE: accounts with new-device sign-in APPROVAL MFA (e.g.
  // carol.white) cannot complete here — after the TOTP they hit an
  // "approve on your other device" gate that needs a second approved device.
  // Use an MFA-free patient (alice.johnson) for unattended recordings.
  if (mfaShown) {
    expect(totpSecret.isNotEmpty, true,
        reason: 'PATIENT_TOTP_SECRET dart-define required for MFA login');
    await holdForCamera(tester, 2);
    final code = generateTotp(totpSecret);
    // OtpInputRow auto-submits via onCompleted at 6 digits.
    await tester.enterText(find.byType(TextField).first, code);
    await tester.pump(const Duration(milliseconds: 600));
    await pumpUntil(
        tester, () => find.text('Medical History').evaluate().isNotEmpty,
        maxHalfSeconds: 40);
  }

  await pumpUntil(tester, () => find.text('Medical History').evaluate().isNotEmpty,
      maxHalfSeconds: 60);
  expect(find.text('Medical History'), findsOneWidget,
      reason: 'Home page must render after login');
  await holdForCamera(tester, 3);
}
