import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models.dart';
import '../repository.dart';
import '../widgets/members_section.dart';
import '../widgets/qr_card.dart';

/// Bearbeitungsansicht für Autor und Manager. Ohne [indizioId] wird ein
/// neues Indizio angelegt (der Ersteller wird automatisch Autor).
class EditScreen extends StatefulWidget {
  const EditScreen({super.key, this.indizioId});
  final String? indizioId;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _repo = IndizioRepository();
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _summary = TextEditingController();

  Indizio? _indizio;
  List<LocationOption> _locations = [];
  IndizioType _type = IndizioType.houseNotice;
  IndizioVisibility _visibility = IndizioVisibility.public;
  String? _locationId;
  bool _published = false;
  final List<_BlockDraft> _blocks = [];

  bool _loading = true;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.indizioId == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_isNew) {
      setState(() => _loading = false);
      return;
    }
    try {
      final results = await Future.wait([
        _repo.getById(widget.indizioId!),
        _repo.locations(),
      ]);
      final ind = results[0] as Indizio;
      _locations = results[1] as List<LocationOption>;
      _indizio = ind;
      _title.text = ind.title;
      _summary.text = ind.summary ?? '';
      _type = ind.type;
      _visibility = ind.visibility;
      _locationId = ind.locationId;
      _published = ind.isPublished;
      for (final b in _blocks) {
        b.dispose();
      }
      _blocks
        ..clear()
        ..addAll(ind.content.map(_BlockDraft.from));
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      if (_isNew) {
        final id = await _repo.create(title: _title.text.trim(), type: _type);
        if (mounted) context.pushReplacement('/edit/$id');
        return;
      }
      await _repo.update(
        _indizio!.id,
        title: _title.text.trim(),
        type: _type,
        summary: _summary.text.trim().isEmpty ? null : _summary.text.trim(),
        content: _blocks.map((b) => b.toBlock()).toList(),
        locationId: _locationId,
        visibility: _visibility,
        isPublished: _published,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Gespeichert')));
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Fehler: ${e.message}')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Indizio löschen?'),
        content: const Text('Das Indizio und alle Mitgliedschaften werden gelöscht. '
            'Gedruckte QR-Codes führen danach ins Leere.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Löschen')),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.delete(_indizio!.id);
    if (mounted) context.go('/my');
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    for (final b in _blocks) {
      b.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ind = _indizio;
    final isAuthor = ind?.myRole == IndizioRole.author;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Neues Indizio' : 'Bearbeiten'),
        actions: [
          if (ind != null)
            IconButton(
              tooltip: 'Scan-Ansicht',
              onPressed: () => context.push('/i/${ind.code}'),
              icon: const Icon(Icons.visibility),
            ),
          if (ind != null && isAuthor)
            IconButton(
              tooltip: 'Löschen',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      floatingActionButton: _loading || _error != null || (ind != null && !ind.canEdit)
          ? null
          : FloatingActionButton.extended(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_isNew ? 'Anlegen' : 'Speichern'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Fehler: $_error'))
              : (ind != null && !ind.canEdit)
                  ? const Center(
                      child: Text('Nur Autor und Manager dürfen bearbeiten.'))
                  : _buildForm(ind),
    );
  }

  Widget _buildForm(Indizio? ind) {
    return Form(
      key: _formKey,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
            children: [
              if (ind != null) QrCard(code: ind.code),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Titel'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Titel fehlt' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<IndizioType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Art'),
                items: [
                  for (final t in IndizioType.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (t) => setState(() => _type = t ?? _type),
              ),
              if (ind != null) ..._details(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _details() => [
        const SizedBox(height: 12),
        TextFormField(
          controller: _summary,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Kurzbeschreibung'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String?>(
          initialValue: _locationId,
          decoration: const InputDecoration(labelText: 'Objekt / Standort'),
          items: [
            const DropdownMenuItem(value: null, child: Text('— keiner —')),
            for (final l in _locations)
              DropdownMenuItem(value: l.id, child: Text(l.name)),
          ],
          onChanged: (v) => setState(() => _locationId = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<IndizioVisibility>(
          initialValue: _visibility,
          decoration: const InputDecoration(labelText: 'Sichtbarkeit beim Scannen'),
          items: [
            for (final v in IndizioVisibility.values)
              DropdownMenuItem(value: v, child: Text(v.label)),
          ],
          onChanged: (v) => setState(() => _visibility = v ?? _visibility),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Veröffentlicht'),
          subtitle: const Text('Entwürfe sehen nur Mitglieder'),
          value: _published,
          onChanged: (v) => setState(() => _published = v),
        ),
        const Divider(height: 32),
        Text('Inhalt', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        for (var i = 0; i < _blocks.length; i++) _blockEditor(i),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _blocks.add(_BlockDraft('text'))),
              icon: const Icon(Icons.notes),
              label: const Text('Text'),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _blocks.add(_BlockDraft('contact'))),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Kontakt'),
            ),
            OutlinedButton.icon(
              onPressed: () => setState(() => _blocks.add(_BlockDraft('link'))),
              icon: const Icon(Icons.link),
              label: const Text('Link'),
            ),
          ],
        ),
        const Divider(height: 32),
        MembersSection(indizioId: _indizio!.id, myRole: _indizio!.myRole),
      ];

  Widget _blockEditor(int i) {
    final b = _blocks[i];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Text(_BlockDraft.labels[b.kind]!,
                    style: Theme.of(context).textTheme.labelLarge),
                const Spacer(),
                IconButton(
                  tooltip: 'Nach oben',
                  onPressed: i == 0
                      ? null
                      : () => setState(() => _blocks.insert(i - 1, _blocks.removeAt(i))),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: 'Nach unten',
                  onPressed: i == _blocks.length - 1
                      ? null
                      : () => setState(() => _blocks.insert(i + 1, _blocks.removeAt(i))),
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: 'Entfernen',
                  onPressed: () => setState(() => _blocks.removeAt(i).dispose()),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            for (final f in b.fields.entries)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: f.value,
                  maxLines: b.kind == 'text' ? null : 1,
                  minLines: b.kind == 'text' ? 3 : 1,
                  decoration: InputDecoration(labelText: _BlockDraft.fieldLabels[f.key]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bearbeitbarer Zustand eines Inhaltsblocks.
class _BlockDraft {
  _BlockDraft(this.kind, [Map<String, String> values = const {}])
      : fields = {
          for (final f in _fieldsFor[kind]!)
            f: TextEditingController(text: values[f] ?? ''),
        };

  factory _BlockDraft.from(ContentBlock b) {
    final j = b.toJson();
    return _BlockDraft(
      j['kind'] as String,
      j.map((k, v) => MapEntry(k, '$v')),
    );
  }

  static const _fieldsFor = {
    'text': ['text'],
    'contact': ['name', 'role', 'phone', 'email'],
    'link': ['label', 'url'],
  };
  static const labels = {'text': 'Text', 'contact': 'Kontakt', 'link': 'Link'};
  static const fieldLabels = {
    'text': 'Text',
    'name': 'Name',
    'role': 'Funktion (z. B. Hausmeister)',
    'phone': 'Telefon',
    'email': 'E-Mail',
    'label': 'Bezeichnung',
    'url': 'Adresse (https://…)',
  };

  final String kind;
  final Map<String, TextEditingController> fields;

  ContentBlock toBlock() => ContentBlock.fromJson({
        'kind': kind,
        for (final e in fields.entries) e.key: e.value.text.trim(),
      });

  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
  }
}
