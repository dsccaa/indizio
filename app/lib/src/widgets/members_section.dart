import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../repository.dart';

/// Mitgliederverwaltung: Autor vergibt alle Rollen, Manager nur "User".
class MembersSection extends StatefulWidget {
  const MembersSection({super.key, required this.indizioId, required this.myRole});
  final String indizioId;
  final IndizioRole? myRole;

  @override
  State<MembersSection> createState() => _MembersSectionState();
}

class _MembersSectionState extends State<MembersSection> {
  final _repo = IndizioRepository();
  final _email = TextEditingController();
  late Future<List<Member>> _future = _repo.members(widget.indizioId);
  IndizioRole _role = IndizioRole.user;
  bool _busy = false;

  bool get _isAuthor => widget.myRole == IndizioRole.author;

  List<IndizioRole> get _assignable =>
      _isAuthor ? IndizioRole.values : const [IndizioRole.user];

  bool _canRemove(Member m) =>
      m.role != IndizioRole.author && (_isAuthor || m.role == IndizioRole.user);

  void _reload() => setState(() => _future = _repo.members(widget.indizioId));

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      _reload();
    } on PostgrestException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mitglieder', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        FutureBuilder<List<Member>>(
          future: _future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return snap.hasError
                  ? Text('Fehler: ${snap.error}')
                  : const LinearProgressIndicator();
            }
            return Column(
              children: [
                for (final m in snap.data!)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text(m.fullName ?? m.email ?? m.userId),
                    subtitle: m.email == null ? null : Text(m.email!),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Chip(label: Text(m.role.label)),
                        if (_canRemove(m))
                          IconButton(
                            tooltip: 'Entfernen',
                            onPressed: _busy
                                ? null
                                : () => _run(() =>
                                    _repo.removeMember(widget.indizioId, m.userId)),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-Mail eines registrierten Kontos',
                ),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<IndizioRole>(
              value: _role,
              items: [
                for (final r in _assignable)
                  DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: (r) => setState(() => _role = r ?? IndizioRole.user),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                        await _repo.addMember(
                            widget.indizioId, _email.text.trim(), _role);
                        _email.clear();
                      }),
              child: const Text('Hinzufügen'),
            ),
          ],
        ),
      ],
    );
  }
}
