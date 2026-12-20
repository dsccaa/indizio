import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';

/// Alle Datenbankzugriffe der App. Berechtigungen prüft die Datenbank (RLS);
/// die App blendet nur aus, was ohnehin nicht erlaubt wäre.
class IndizioRepository {
  IndizioRepository([SupabaseClient? client])
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  User? get currentUser => _db.auth.currentUser;

  /// Scan: funktioniert auch ohne Anmeldung, liefert `null`, wenn der Code
  /// unbekannt oder nicht sichtbar ist.
  Future<Indizio?> getByCode(String code) async {
    final rows = await _db.rpc('get_indizio_by_code', params: {'_code': code}) as List;
    if (rows.isEmpty) return null;
    return Indizio.fromJson(Map<String, dynamic>.from(rows.first));
  }

  /// Alle Indizios, in denen ich Mitglied bin (oder alle für Admin/Owner).
  Future<List<Indizio>> myIndizios() async {
    final uid = currentUser?.id;
    final rows = await _db
        .from('indizios')
        .select('*, locations(name, address), indizio_members(role, user_id)')
        .order('updated_at', ascending: false);
    return rows.map((r) {
      final members = (r['indizio_members'] as List? ?? []);
      final mine = members.cast<Map>().where((m) => m['user_id'] == uid);
      final role = mine.isEmpty ? null : mine.first['role'] as String?;
      return Indizio.fromJson({
        ...r,
        'my_role': role,
        'can_edit': role == 'author' || role == 'manager',
      });
    }).toList();
  }

  Future<Indizio> getById(String id) async {
    final r = await _db
        .from('indizios')
        .select('*, locations(name, address)')
        .eq('id', id)
        .single();
    final code = r['code'] as String;
    // Rolle und Bearbeitungsrecht liefert die Scan-Funktion
    final scan = await getByCode(code);
    return Indizio.fromJson({
      ...r,
      'my_role': scan?.myRole?.db,
      'can_edit': scan?.canEdit ?? false,
    });
  }

  Future<String> create({
    required String title,
    required IndizioType type,
  }) async {
    final r = await _db
        .from('indizios')
        .insert({'title': title, 'type': type.db})
        .select('id')
        .single();
    return r['id'] as String;
  }

  Future<void> update(
    String id, {
    required String title,
    required IndizioType type,
    String? summary,
    required List<ContentBlock> content,
    String? locationId,
    required IndizioVisibility visibility,
    required bool isPublished,
  }) async {
    await _db.from('indizios').update({
      'title': title,
      'type': type.db,
      'summary': summary,
      'content': content.map((b) => b.toJson()).toList(),
      'location_id': locationId,
      'visibility': visibility.db,
      'is_published': isPublished,
    }).eq('id', id);
  }

  Future<void> delete(String id) => _db.from('indizios').delete().eq('id', id);

  Future<List<LocationOption>> locations() async {
    final rows = await _db.from('locations').select('id, name').order('name');
    return rows.map((r) => LocationOption(r['id'], r['name'])).toList();
  }

  Future<List<Member>> members(String indizioId) async {
    final rows = await _db.rpc('list_indizio_members',
        params: {'_indizio_id': indizioId}) as List;
    return rows.map((r) => Member.fromJson(Map<String, dynamic>.from(r))).toList();
  }

  Future<void> addMember(String indizioId, String email, IndizioRole role) =>
      _db.rpc('add_indizio_member', params: {
        '_indizio_id': indizioId,
        '_email': email,
        '_role': role.db,
      });

  Future<void> removeMember(String indizioId, String userId) => _db
      .from('indizio_members')
      .delete()
      .eq('indizio_id', indizioId)
      .eq('user_id', userId);
}
