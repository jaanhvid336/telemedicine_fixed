import 'package:flutter/material.dart';
import 'app_theme.dart';

class AccountForm extends StatelessWidget {
  const AccountForm({
    super.key,
    required this.title,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
    required this.error,
    required this.loading,
    required this.otherAction,
  });

  final String title;
  final List<Widget> fields;
  final String submitLabel;
  final VoidCallback onSubmit;
  final String error;
  final bool loading;
  final Widget otherAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.health_and_safety_outlined,
                    color: CareColors.teal,
                    size: 44,
                  ),
                  const SizedBox(height: 6),
                  Text('Nabha Seva', style: text.titleLarge),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(title, style: text.headlineSmall),
                            const SizedBox(height: 22),
                            for (final field in fields) ...[
                              field,
                              const SizedBox(height: 16),
                            ],
                            if (error.isNotEmpty) ...[
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  error,
                                  style: const TextStyle(
                                    color: CareColors.danger,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            FilledButton(
                              onPressed: loading ? null : onSubmit,
                              child: loading
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(submitLabel),
                            ),
                            const SizedBox(height: 6),
                            otherAction,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
