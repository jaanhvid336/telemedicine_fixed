import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/prescriptions.dart';
import '../../ui/app_theme.dart';
import '../../ui/clinic_widgets.dart';

class PatientPrescriptions extends StatelessWidget {
  const PatientPrescriptions({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const CareNotice('Sign in to continue.');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('prescriptions')
          .where('patientId', isEqualTo: user.uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: CareNotice('Unable to load prescriptions.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: CareNotice(
              'Your prescriptions will appear here after a consultation.',
              icon: Icons.medication_outlined,
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final doc = docs[index];
            return PrescriptionCard(
              key: ValueKey(doc.id),
              id: doc.id,
              record: doc.data(),
            );
          },
        );
      },
    );
  }
}

enum _Action { view, download, share }

class PrescriptionCard extends StatefulWidget {
  const PrescriptionCard({
    super.key,
    required this.id,
    required this.record,
    this.forDoctor = false,
  });
  final bool forDoctor;
  final String id;
  final Map<String, dynamic> record;

  @override
  State<PrescriptionCard> createState() => _PrescriptionCardState();
}

class _PrescriptionCardState extends State<PrescriptionCard> {
  final _imageKey = GlobalKey();
  bool _busy = false;
  String get _name => 'prescription_${widget.id}.png';

  void _notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _open(_Action action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _capturePrescriptionImage();
      if (!mounted) return;
      if (action != _Action.download) setState(() => _busy = false);
      switch (action) {
        case _Action.view:
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Prescription image')),
                body: SafeArea(
                  child: Center(
                    child: InteractiveViewer(
                      minScale: 0.75,
                      maxScale: 4,
                      child: Image.memory(bytes, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
            ),
          );
        case _Action.download:
          await _download(bytes);
        case _Action.share:
          await _confirmShare(bytes);
      }
    } catch (_) {
      _notify('Could not create the image. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List> _capturePrescriptionImage() async {
    await WidgetsBinding.instance.endOfFrame;
    final renderObject = _imageKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('The prescription image is not ready.');
    }
    final image = await renderObject.toImage(pixelRatio: 3);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not create the image.');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  Future<void> _download(Uint8List bytes) async {
    try {
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save prescription image',
        fileName: _name,
        type: FileType.custom,
        allowedExtensions: const ['png'],
        bytes: bytes,
      );
      if (kIsWeb) {
        _notify('Image download started. Check your browser downloads.');
      } else if (path != null) {
        _notify('Image saved to $path.');
      }
    } catch (_) {
      _notify('Could not save the image. Try another location.');
    }
  }

  // Confirm before sharing so users can reconsider sharing a medical record.
  // Share the locally rendered image, not a file URL or download token.
  Future<void> _confirmShare(Uint8List bytes) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Share this image?'),
        content: const Text(
          'This image contains private medical details. The recipient can save or forward it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          Builder(
            builder: (anchor) => FilledButton(
              onPressed: () async {
                final box = anchor.findRenderObject() as RenderBox;
                final rect = box.localToGlobal(Offset.zero) & box.size;
                Navigator.pop(dialogContext);
                try {
                  await SharePlus.instance.share(
                    ShareParams(
                      files: [
                        XFile.fromData(
                          bytes,
                          mimeType: 'image/png',
                          name: _name,
                        ),
                      ],
                      fileNameOverrides: [_name],
                      sharePositionOrigin: rect,
                      downloadFallbackEnabled: false,
                      mailToFallbackEnabled: false,
                    ),
                  );
                } catch (_) {
                  _notify(
                    'Image sharing is unavailable here. Save the image and attach it manually.',
                  );
                }
              },
              child: const Text('Choose recipient'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final text = Theme.of(context).textTheme;
    final fee = record['fee'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(
              key: _imageKey,
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: CareColors.mint,
                          foregroundColor: CareColors.teal,
                          child: Icon(Icons.medication_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.forDoctor
                                    ? record['patientName']?.toString() ??
                                          'Patient'
                                    : record['doctorName']?.toString() ??
                                          'Doctor',
                                style: text.titleMedium,
                              ),
                              Text(
                                issuedOn(record['createdAt']),
                                style: text.bodyMedium?.copyWith(
                                  color: CareColors.teal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 28),
                    Text(
                      record['disease']?.toString() ?? 'Diagnosis not recorded',
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.forDoctor
                          ? "Doctor: ${record['doctorName'] ?? 'Not recorded'}"
                          : "Patient: ${record['patientName'] ?? 'Not recorded'}",
                    ),
                    const SizedBox(height: 8),
                    Text("Medicines: ${record['medicines'] ?? 'Not recorded'}"),
                    Text("Dosage: ${record['dosage'] ?? 'Not recorded'}"),
                    const SizedBox(height: 12),
                    Text(
                      fee is num
                          ? 'Consultation fee: ₹${fee.toStringAsFixed(2)}'
                          : 'Fee not recorded',
                      style: text.labelLarge?.copyWith(color: CareColors.teal),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.visibility_outlined, size: 19),
                  label: const Text('View'),
                  onPressed: _busy ? null : () => _open(_Action.view),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined, size: 19),
                  label: const Text('Save image'),
                  onPressed: _busy ? null : () => _open(_Action.download),
                ),
                if (!widget.forDoctor)
                  TextButton.icon(
                    icon: const Icon(Icons.share_outlined, size: 19),
                    label: const Text('Share'),
                    onPressed: _busy ? null : () => _open(_Action.share),
                  ),
              ],
            ),
            if (_busy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(semanticsLabel: 'Preparing image'),
            ],
          ],
        ),
      ),
    );
  }
}
