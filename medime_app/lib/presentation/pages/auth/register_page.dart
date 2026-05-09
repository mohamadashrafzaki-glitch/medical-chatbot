import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../blocs/auth/auth_bloc.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  int _step = 1;
  final _emailC = TextEditingController();
  final _passC = TextEditingController();
  final _firstC = TextEditingController();
  final _lastC = TextEditingController();
  final _phoneC = TextEditingController();

  @override
  void dispose() {
    _emailC.dispose(); _passC.dispose(); _firstC.dispose();
    _lastC.dispose(); _phoneC.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (ctx, state) {
        if (state is Authenticated) context.go('/');
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message), backgroundColor: AppColors.error));
        }
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF), Colors.white]),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                Text('MediMe', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: AppColors.primary)),
                const SizedBox(height: 4),
                Text('Create Your Account', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                // Step indicator (2 steps)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(2, (i) =>
                  Container(width: 48, height: 4, margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: i < _step ? AppColors.primary : AppColors.divider,
                      borderRadius: BorderRadius.circular(2))),
                )),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16)]),
                  child: _step == 1 ? _stepCredentials() : _stepPersonalInfo(),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Flexible(child: Text('Already have an account? ')),
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: Text('Sign In', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepCredentials() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Step 1 of 2: Credentials', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      TextField(controller: _emailC, keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
      const SizedBox(height: 12),
      TextField(controller: _passC, obscureText: true,
        decoration: const InputDecoration(labelText: 'Password (min 8 chars)', prefixIcon: Icon(Icons.lock_outline))),
      const SizedBox(height: 20),
      SizedBox(width: double.infinity, height: 48, child: ElevatedButton(
        onPressed: () {
          if (_emailC.text.isEmpty || !_emailC.text.contains('@')) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Please enter a valid email address')));
            return;
          }
          if (_passC.text.length < 8) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Password must be at least 8 characters')));
            return;
          }
          setState(() => _step = 2);
        },
        child: const Text('Next'),
      )),
    ]);
  }

  Widget _stepPersonalInfo() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Step 2 of 2: Personal Info', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      TextField(controller: _firstC, decoration: const InputDecoration(labelText: 'First Name', prefixIcon: Icon(Icons.person_outline))),
      const SizedBox(height: 12),
      TextField(controller: _lastC, decoration: const InputDecoration(labelText: 'Last Name', prefixIcon: Icon(Icons.person_outline))),
      const SizedBox(height: 12),
      TextField(controller: _phoneC, decoration: const InputDecoration(labelText: 'Phone (optional)', prefixIcon: Icon(Icons.phone_outlined)),
        keyboardType: TextInputType.phone),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => setState(() => _step = 1), child: const Text('Back'))),
        const SizedBox(width: 12),
        Expanded(child: BlocBuilder<AuthBloc, AuthState>(builder: (ctx, state) =>
          ElevatedButton(
            onPressed: state is AuthLoading ? null : () {
              if (_firstC.text.trim().isEmpty || _lastC.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('First and last name are required')));
                return;
              }
              context.read<AuthBloc>().add(RegisterRequested({
                'role': 'patient',
                'email': _emailC.text.trim(),
                'password': _passC.text,
                'firstName': _firstC.text.trim(),
                'lastName': _lastC.text.trim(),
                'phone': _phoneC.text.trim(),
              }));
            },
            child: state is AuthLoading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Text('Create Account'),
          ),
        )),
      ]),
    ]);
  }
}
