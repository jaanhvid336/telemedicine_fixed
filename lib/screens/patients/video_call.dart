import 'package:flutter/material.dart';
import '../../ui/app_theme.dart';

class VideoCallPage extends StatelessWidget {
  const VideoCallPage({super.key, required this.phoneNo});
  final String phoneNo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Video call')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const CircleAvatar(
                        radius: 32,
                        backgroundColor: CareColors.mint,
                        child: Icon(
                          Icons.phone_outlined,
                          size: 30,
                          color: CareColors.teal,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Doctor contact number',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        phoneNo.trim().isEmpty ? 'Not provided' : phoneNo,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 12),
                      const Text(
                        'In-app video calls are not available yet.',
                        style: TextStyle(color: CareColors.slate),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
