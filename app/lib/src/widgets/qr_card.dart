import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config.dart';
import '../models.dart';

/// QR-Code und Scan-Code eines Indizios zum Ausdrucken/Aufhängen.
class QrCard extends StatelessWidget {
  const QrCard({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final payload = qrPayloadFor(code, AppConfig.publicBaseUrl);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            QrImageView(
              data: payload,
              size: 200,
              backgroundColor: Colors.white,
            ),
            const SizedBox(height: 8),
            SelectableText(
              code,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(letterSpacing: 4, fontWeight: FontWeight.bold),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: payload));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('QR-Inhalt kopiert')),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('QR-Inhalt kopieren'),
            ),
          ],
        ),
      ),
    );
  }
}
