import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _code = TextEditingController();
  String? _error;

  void _open() {
    final code = parseIndizioCode(_code.text);
    if (code == null) {
      setState(() => _error = 'Bitte einen gültigen Code eingeben');
      return;
    }
    context.push('/i/$code');
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = Supabase.instance.client.auth.currentUser != null;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('INDIZIO'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push(loggedIn ? '/my' : '/login'),
            icon: Icon(loggedIn ? Icons.folder_open : Icons.login),
            label: Text(loggedIn ? 'Meine Indizios' : 'Anmelden'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Icon(Icons.qr_code_2, size: 96, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Text(
                'Hausaushang, Schlüssel oder Schild scannen und alle Infos sehen.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: () => context.push('/scan'),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('QR-Code scannen'),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'oder Code eingeben',
                  errorText: _error,
                  suffixIcon: IconButton(
                    onPressed: _open,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
                onSubmitted: (_) => _open(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
