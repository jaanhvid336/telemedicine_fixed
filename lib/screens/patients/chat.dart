import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../ui/app_theme.dart';
import '../../ui/clinic_widgets.dart';

class ChatPage extends StatefulWidget {
  final String appointmentId;
  final String otherUserName;
  final bool isAccepted;

  const ChatPage({
    super.key,
    required this.appointmentId,
    required this.otherUserName,
    required this.isAccepted,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _controller = TextEditingController();
  final currentUser = FirebaseAuth.instance.currentUser!;

  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > 4000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Keep each message under 4,000 characters.'),
        ),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.appointmentId)
          .collection('messages')
          .add({
            'text': text,
            'senderId': currentUser.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
      if (mounted && _controller.text.trim() == text) _controller.clear();
    } on FirebaseException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not send the message. Please retry.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.otherUserName, overflow: TextOverflow.ellipsis),
        actions: [
          if (widget.isAccepted)
            IconButton(
              icon: const Icon(Icons.videocam_off_outlined),
              tooltip: 'Video calling is not available yet',
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Video calling is not available yet.'),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              children: [
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('appointments')
                        .doc(widget.appointmentId)
                        .collection('messages')
                        .orderBy('createdAt')
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Center(
                          child: CareNotice('Unable to load messages.'),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final messages = snapshot.data!.docs;
                      if (messages.isEmpty) {
                        return const Center(
                          child: CareNotice(
                            'No messages yet.',
                            icon: Icons.chat_bubble_outline,
                          ),
                        );
                      }
                      return ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final msg = messages[messages.length - 1 - index]
                              .data();
                          final mine = msg['senderId'] == currentUser.uid;
                          return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 510),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              margin: EdgeInsets.only(
                                top: 4,
                                bottom: 4,
                                left: mine ? 36 : 0,
                                right: mine ? 0 : 36,
                              ),
                              decoration: BoxDecoration(
                                color: mine ? CareColors.navy : CareColors.mint,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                msg['text'] ?? '',
                                style: TextStyle(
                                  color: mine ? Colors.white : CareColors.ink,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                if (widget.isAccepted)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            minLines: 1,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText: 'Type a message',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton.filled(
                          tooltip: 'Send',
                          icon: const Icon(Icons.send_rounded),
                          onPressed: _sending ? null : _send,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
