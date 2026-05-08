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
  final _formData = <String, dynamic>{};
  final _emailC = TextEditingController();
  final _passC = TextEditingController();
  final _firstC = TextEditingController();
  final _lastC = TextEditingController();
  final _phoneC = TextEditingController();
  String _role = 'patient';

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (ctx, state) {
        if (state is Authenticated) context.go('/');
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message), backgroundColor: AppColors.error));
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
                // Step indicator
                Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(3, (i) =>
                  Container(width: 40, height: 4, margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(color: i < _step ? AppColors.primary : AppColors.divider, borderRadius: BorderRadius.circular(2))),
                )),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 16)]),
                  child: _buildStep(),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Already have an account? '),
                  TextButton(onPressed: () => context.go('/login'), child: Text('Sign In', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case 1: return _stepAccountType();
      case 2: return _stepCredentials();
      case 3: return _stepPersonalInfo();
      default: return const SizedBox();
    }
  }

  Widget _stepAccountType() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Account Type', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      ...['patient', 'doctor', 'hospital', 'pharmacy'].map((role) =>
        RadioListTile<String>(
          title: Text(role[0].toUpperCase() + role.substring(1), style: const TextStyle(fontWeight: FontWeight.w500)),
          value: role, groupValue: _role,
          onChanged: (v) => setState(() => _role = v!),
          activeColor: AppColors.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(width: double.infinity, height: 48, child: ElevatedButton(
        onPressed: () => setState(() { _formData['role'] = _role; _step = 2; }),
        child: const Text('Next'),
      )),
    ]);
  }

  Widget _stepCredentials() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Credentials', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      TextField(controller: _emailC, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
      const SizedBox(height: 12),
      TextField(controller: _passC, obscureText: true, decoration: const InputDecoration(labelText: 'Password (min 8 chars)', prefixIcon: Icon(Icons.lock_outline))),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => setState(() => _step = 1), child: const Text('Back'))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(
          onPressed: () => setState(() { _formData['email'] = _emailC.text; _formData['password'] = _passC.text; _step = 3; }),
          child: const Text('Next'),
        )),
      ]),
    ]);
  }

  Widget _stepPersonalInfo() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Personal Info', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      TextField(controller: _firstC, decoration: const InputDecoration(labelText: 'First Name')),
      const SizedBox(height: 12),
      TextField(controller: _lastC, decoration: const InputDecoration(labelText: 'Last Name')),
      const SizedBox(height: 12),
      TextField(controller: _phoneC, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => setState(() => _step = 2), child: const Text('Back'))),
        const SizedBox(width: 12),
        Expanded(child: BlocBuilder<AuthBloc, AuthState>(builder: (ctx, state) =>
          ElevatedButton(
            onPressed: state is AuthLoading ? null : () {
              _formData['firstName'] = _firstC.text;
              _formData['lastName'] = _lastC.text;
              _formData['phone'] = _phoneC.text;
              context.read<AuthBloc>().add(RegisterRequested(_formData));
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
