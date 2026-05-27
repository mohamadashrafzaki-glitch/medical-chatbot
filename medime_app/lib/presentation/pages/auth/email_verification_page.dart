import 'package:flutter/material.dart';
import 'register/verify_email_page.dart';

/// Router entry point for /verify-email.
/// Wraps VerifyEmailPage; when extra is just a String email (legacy path),
/// registrationData is left empty and the page forwards on OTP success.
class EmailVerificationPage extends StatelessWidget {
  final String email;
  const EmailVerificationPage({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    return VerifyEmailPage(
      email: email,
      registrationData: const {},
    );
  }
}
