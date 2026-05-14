import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_client.dart';
import '../../../core/di/service_locator.dart';

class ResetPasswordPage extends StatefulWidget {
  final String token;
  const ResetPasswordPage({super.key, required this.token});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _error;
  bool _loading = false;
  bool _done = false;

  Future<void> _submit() async {
    final pw = _passwordCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();
    if (pw.length < 8) { setState(() => _error = 'Minimum 8 characters'); return; }
    if (pw != confirm)  { setState(() => _error = 'Passwords do not match'); return; }

    setState(() { _loading = true; _error = null; });
    try {
      await getIt<ApiClient>().post('/auth/reset-password', data: {
        'token': widget.token,
        'newPassword': pw,
      });
      setState(() { _done = true; _loading = false; });
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) context.go('/login');
    } catch (e) {
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.token.isEmpty) {
      return Scaffold(
        body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Invalid reset link.', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 16),
          TextButton(onPressed: () => context.go('/forgot-password'), child: const Text('Request new link')),
        ])),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password'), automaticallyImplyLeading: false),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_done) ...[
              const Icon(Icons.check_circle, color: Colors.green, size: 64),
              const SizedBox(height: 16),
              const Text('Password reset! Redirecting...', textAlign: TextAlign.center),
            ] else ...[
              TextField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New Password'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Confirm Password'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Set New Password'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
