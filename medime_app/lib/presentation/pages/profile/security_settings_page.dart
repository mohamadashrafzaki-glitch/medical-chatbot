import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';

class SecuritySettingsPage extends StatefulWidget {
  const SecuritySettingsPage({super.key});
  @override State<SecuritySettingsPage> createState() => _SecuritySettingsPageState();
}

class _SecuritySettingsPageState extends State<SecuritySettingsPage> {
  bool _mfaEnabled = false;
  String? _qrCodeDataUrl;
  String? _manualKey;
  final _totpController = TextEditingController();
  String? _message;
  bool _isError = false;

  @override
  void dispose() {
    _totpController.dispose();
    super.dispose();
  }

  void _showMessage(String msg, {bool error = false}) {
    setState(() { _message = msg; _isError = error; });
  }

  void _setupMfa() {
    context.read<AuthBloc>().add(SetupMfaRequested());
  }

  void _enableMfa() {
    final code = _totpController.text.trim();
    if (code.length != 6) {
      _showMessage('Enter the 6-digit code from your authenticator app.', error: true);
      return;
    }
    context.read<AuthBloc>().add(EnableMfaRequested(code));
  }

  void _disableMfa() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Disable MFA'),
        content: const Text('Are you sure you want to disable two-factor authentication? This will make your account less secure.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              Navigator.pop(context);
              context.read<AuthBloc>().add(DisableMfaRequested());
            },
            child: const Text('Disable'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is MfaSetupReady) {
          setState(() { _qrCodeDataUrl = state.qrCodeDataUrl; _manualKey = state.manualEntryKey; _message = null; });
        }
        if (state is MfaEnabled) {
          setState(() { _mfaEnabled = true; _qrCodeDataUrl = null; _manualKey = null; _totpController.clear(); });
          _showMessage('MFA enabled successfully.');
        }
        if (state is MfaDisabled) {
          setState(() { _mfaEnabled = false; });
          _showMessage('MFA has been disabled.');
        }
        if (state is AuthError) {
          _showMessage(state.message, error: true);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Security Settings'),
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _SectionCard(
              icon: Icons.shield_outlined,
              title: 'Two-Factor Authentication',
              subtitle: _mfaEnabled ? 'Enabled — your account is protected' : 'Add an extra layer of security',
              statusColor: _mfaEnabled ? Colors.green : AppColors.textSecondary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_message != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: _isError ? AppColors.error.withOpacity(0.08) : Colors.green.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: (_isError ? AppColors.error : Colors.green).withOpacity(0.3)),
                      ),
                      child: Text(_message!, style: TextStyle(color: _isError ? AppColors.error : Colors.green, fontSize: 13)),
                    ),

                  if (!_mfaEnabled && _qrCodeDataUrl == null)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.qr_code_2),
                        label: const Text('Set Up Authenticator App'),
                        onPressed: _setupMfa,
                      ),
                    ),

                  if (_qrCodeDataUrl != null) ...[
                    const Text('1. Scan this QR code with Google Authenticator or Authy:', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Center(
                      child: Image.memory(
                        base64Decode(_qrCodeDataUrl!.split(',').last),
                        width: 200, height: 200,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_manualKey != null) ...[
                      const Text('Or enter this key manually:', style: TextStyle(fontSize: 13, color: Colors.grey)),
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: _manualKey!));
                          _showMessage('Key copied to clipboard.');
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: const Color(0xFFF0F9FF), borderRadius: BorderRadius.circular(8)),
                          child: Row(children: [
                            Expanded(child: Text(_manualKey!, style: const TextStyle(fontFamily: 'monospace', fontSize: 13))),
                            const Icon(Icons.copy, size: 16, color: Colors.grey),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    const Text('2. Enter the 6-digit code to confirm:', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _totpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 6),
                      decoration: const InputDecoration(counterText: '', hintText: '000000'),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(onPressed: _enableMfa, child: const Text('Enable MFA')),
                    ),
                  ],

                  if (_mfaEnabled) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: Icon(Icons.no_encryption_outlined, color: AppColors.error),
                        label: Text('Disable MFA', style: TextStyle(color: AppColors.error)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.error)),
                        onPressed: _disableMfa,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color statusColor;
  final Widget child;
  const _SectionCard({required this.icon, required this.title, required this.subtitle, required this.statusColor, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(subtitle, style: TextStyle(fontSize: 13, color: statusColor)),
              ],
            )),
          ]),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
