import 'package:flutter/material.dart';
import '../services/auth_services.dart';
import '../utils/role_redirect.dart';
import '../ui/account_form.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final AuthService authService = AuthService();

  bool loading = false;
  String error = '';

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (loading) return;
    if (email.text.trim().isEmpty || password.text.trim().isEmpty) {
      setState(() => error = 'Enter your email and password.');
      return;
    }
    setState(() {
      loading = true;
      error = '';
    });
    try {
      await authService.loginUser(
        email: email.text.trim(),
        password: password.text.trim(),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const RoleRedirect()),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = 'Could not sign in. Check your details and connection.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AccountForm(
      title: 'Welcome back',
      submitLabel: 'Log in',
      onSubmit: _submit,
      loading: loading,
      error: error,
      fields: [
        TextField(
          controller: email,
          autofillHints: const [AutofillHints.email],
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        TextField(
          controller: password,
          obscureText: true,
          onSubmitted: (_) => _submit(),
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_outline),
          ),
        ),
      ],
      otherAction: TextButton(
        onPressed: loading
            ? null
            : () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RegisterScreen()),
              ),
        child: const Text('Create an account'),
      ),
    );
  }
}
