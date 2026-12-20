import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../repository.dart';
import '../widgets/content_blocks_view.dart';

/// Scan-Ansicht: zeigt ein Indizio per Code, auch ohne Anmeldung.
class ViewScreen extends StatefulWidget {
  const ViewScreen({super.key, required this.code});
  final String code;

  @override
  State<ViewScreen> createState() => _ViewScreenState();
}

class _ViewScreenState extends State<ViewScreen> {
  final _repo = IndizioRepository();
  late Future<Indizio?> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _future = _repo.getByCode(parseIndizioCode(widget.code) ?? widget.code);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Indizio?>(
      future: _future,
      builder: (context, snap) {
        final ind = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(ind?.title ?? 'INDIZIO'),
            actions: [
              IconButton(
                tooltip: 'Startseite',
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.home),
              ),
            ],
          ),
          floatingActionButton: ind != null && ind.canEdit
              ? FloatingActionButton.extended(
                  onPressed: () async {
                    await context.push('/edit/${ind.id}');
                    setState(_load);
                  },
                  icon: const Icon(Icons.edit),
                  label: const Text('Bearbeiten'),
                )
              : null,
          body: switch (snap.connectionState) {
            ConnectionState.done when snap.hasError => _Message(
                icon: Icons.error_outline,
                text: 'Konnte nicht geladen werden.\n${snap.error}',
                onRetry: () => setState(_load),
              ),
            ConnectionState.done when ind == null => _Message(
                icon: Icons.search_off,
                text: 'Kein Indizio mit dem Code ${widget.code} gefunden '
                    'oder es ist nicht öffentlich.\n'
                    'Mitglieder sehen es nach der Anmeldung.',
                onLogin: () => context.push('/login?next=/i/${widget.code}'),
              ),
            ConnectionState.done => _Details(ind!),
            _ => const Center(child: CircularProgressIndicator()),
          },
        );
      },
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.ind);
  final Indizio ind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text(ind.type.label)),
                if (!ind.isPublished)
                  const Chip(
                    avatar: Icon(Icons.visibility_off, size: 18),
                    label: Text('Entwurf'),
                  ),
                if (ind.myRole != null)
                  Chip(
                    avatar: const Icon(Icons.badge, size: 18),
                    label: Text('Du bist ${ind.myRole!.label}'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(ind.title, style: theme.textTheme.headlineMedium),
            if (ind.locationName != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.place, size: 18),
                const SizedBox(width: 4),
                Expanded(
                  child: Text([ind.locationName, ind.locationAddress]
                      .whereType<String>()
                      .join(', ')),
                ),
              ]),
            ],
            if ((ind.summary ?? '').isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(ind.summary!, style: theme.textTheme.titleMedium),
            ],
            const SizedBox(height: 20),
            ContentBlocksView(blocks: ind.content),
            if (ind.updatedAt != null)
              Text(
                'Stand: ${_date(ind.updatedAt!.toLocal())} · Code ${ind.code}',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.onRetry, this.onLogin});
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            if (onRetry != null)
              OutlinedButton(onPressed: onRetry, child: const Text('Erneut versuchen')),
            if (onLogin != null)
              OutlinedButton(onPressed: onLogin, child: const Text('Anmelden')),
          ],
        ),
      ),
    );
  }
}
