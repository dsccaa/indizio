import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../repository.dart';

/// Übersicht der Indizios, in denen ich Autor, Manager oder User bin.
class MyIndiziosScreen extends StatefulWidget {
  const MyIndiziosScreen({super.key});

  @override
  State<MyIndiziosScreen> createState() => _MyIndiziosScreenState();
}

class _MyIndiziosScreenState extends State<MyIndiziosScreen> {
  final _repo = IndizioRepository();
  late Future<List<Indizio>> _future = _repo.myIndizios();

  void _reload() => setState(() => _future = _repo.myIndizios());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meine Indizios'),
        actions: [
          IconButton(
            tooltip: 'Scannen',
            onPressed: () => context.push('/scan'),
            icon: const Icon(Icons.qr_code_scanner),
          ),
          IconButton(
            tooltip: 'Abmelden',
            onPressed: () async {
              await Supabase.instance.client.auth.signOut();
              if (context.mounted) context.go('/');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/new');
          _reload();
        },
        icon: const Icon(Icons.add),
        label: const Text('Neues Indizio'),
      ),
      body: FutureBuilder<List<Indizio>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Fehler: ${snap.error}'));
          }
          final items = snap.data!;
          if (items.isEmpty) {
            return const Center(
              child: Text('Noch keine Indizios. Lege dein erstes an.'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final ind = items[i];
                return ListTile(
                  leading: Icon(_iconFor(ind.type)),
                  title: Text(ind.title),
                  subtitle: Text([
                    ind.code,
                    ind.type.label,
                    if (ind.locationName != null) ind.locationName!,
                    if (!ind.isPublished) 'Entwurf',
                  ].join(' · ')),
                  trailing: ind.myRole == null ? null : Chip(label: Text(ind.myRole!.label)),
                  onTap: () async {
                    await context.push(ind.canEdit ? '/edit/${ind.id}' : '/i/${ind.code}');
                    _reload();
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }

  static IconData _iconFor(IndizioType t) => switch (t) {
        IndizioType.houseNotice => Icons.article,
        IndizioType.key => Icons.key,
        IndizioType.parking => Icons.local_parking,
        IndizioType.contactPerson => Icons.contact_phone,
        IndizioType.info => Icons.info,
        IndizioType.other => Icons.category,
      };
}
