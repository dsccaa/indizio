import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';

/// Zeigt die Inhaltsblöcke eines Indizios (Scan-Ansicht).
class ContentBlocksView extends StatelessWidget {
  const ContentBlocksView({super.key, required this.blocks});
  final List<ContentBlock> blocks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final b in blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: switch (b) {
              TextBlock() => SelectableText(b.text,
                  style: Theme.of(context).textTheme.bodyLarge),
              ContactBlock() => _ContactCard(b),
              LinkBlock() => Card(
                  child: ListTile(
                    leading: const Icon(Icons.link),
                    title: Text(b.label.isEmpty ? b.url : b.label),
                    onTap: () => _launch(b.url),
                  ),
                ),
            },
          ),
      ],
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard(this.c);
  final ContactBlock c;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: const Icon(Icons.person),
              title: Text(c.name),
              subtitle: c.role.isEmpty ? null : Text(c.role),
            ),
            if (c.phone.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.phone),
                title: Text(c.phone),
                onTap: () => _launch('tel:${c.phone.replaceAll(' ', '')}'),
              ),
            if (c.email.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.email),
                title: Text(c.email),
                onTap: () => _launch('mailto:${c.email}'),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> _launch(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
