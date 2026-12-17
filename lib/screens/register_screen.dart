import 'package:flutter/material.dart';
import '../services/auth_services.dart';
import '../ui/account_form.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final AuthService authService = AuthService();

  String role = 'patient';
  bool loading = false;
  String error = '';

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (loading) return;
    if (name.text.trim().isEmpty || name.text.trim().length > 200) {
      setState(() => error = 'Enter a name of up to 200 characters.');
      return;
    }
    if (email.text.trim().isEmpty || password.text.trim().isEmpty) {
      setState(() => error = 'Enter your email and password.');
      return;
    }
    setState(() {
      loading = true;
      error = '';
    });
    final result = await authService.registerUser(
      name: name.text.trim(),
      email: email.text.trim(),
      password: password.text.trim(),
      role: role,
    );
    if (!mounted) return;
    if (result == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      loading = false;
      error = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AccountForm(
      title: 'Create account',
      submitLabel: 'Register',
      onSubmit: _submit,
      loading: loading,
      error: error,
      fields: [
        TextField(
          controller: name,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Full name',
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        TextField(
          controller: email,
          textInputAction: TextInputAction.next,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        TextField(
          controller: password,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: const InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_outline),
          ),
        ),
        DropdownButtonFormField<String>(
          initialValue: role,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Account type',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
          items: const [
            DropdownMenuItem(value: 'patient', child: Text('Patient')),
            DropdownMenuItem(value: 'doctor', child: Text('Doctor')),
          ],
          onChanged: loading
              ? null
              : (value) {
                  if (value != null) setState(() => role = value);
                },
        ),
      ],
      otherAction: TextButton(
        onPressed: loading ? null : () => Navigator.pop(context),
        child: const Text('Back to login'),
      ),
    );
  }
}
