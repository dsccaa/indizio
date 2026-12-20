enum IndizioType {
  houseNotice('house_notice', 'Hausaushang'),
  key('key', 'Schlüssel'),
  parking('parking', 'Parkplatz'),
  contactPerson('contact_person', 'Ansprechpartner'),
  info('info', 'Info'),
  other('other', 'Sonstiges');

  const IndizioType(this.db, this.label);
  final String db;
  final String label;

  static IndizioType fromDb(String? v) =>
      values.firstWhere((t) => t.db == v, orElse: () => IndizioType.other);
}

enum IndizioRole {
  author('author', 'Autor'),
  manager('manager', 'Manager'),
  user('user', 'User');

  const IndizioRole(this.db, this.label);
  final String db;
  final String label;

  static IndizioRole? fromDb(String? v) =>
      v == null ? null : values.firstWhere((r) => r.db == v);
}

enum IndizioVisibility {
  public('public', 'Öffentlich (jeder mit dem Code)'),
  members('members', 'Nur Mitglieder');

  const IndizioVisibility(this.db, this.label);
  final String db;
  final String label;

  static IndizioVisibility fromDb(String? v) =>
      values.firstWhere((x) => x.db == v, orElse: () => IndizioVisibility.public);
}

/// Ein Inhaltsblock eines Indizios (gespeichert in `indizios.content`).
sealed class ContentBlock {
  const ContentBlock();

  Map<String, dynamic> toJson();

  static ContentBlock fromJson(Map<String, dynamic> j) {
    switch (j['kind']) {
      case 'contact':
        return ContactBlock(
          name: j['name'] ?? '',
          role: j['role'] ?? '',
          phone: j['phone'] ?? '',
          email: j['email'] ?? '',
        );
      case 'link':
        return LinkBlock(label: j['label'] ?? '', url: j['url'] ?? '');
      default:
        return TextBlock(text: j['text'] ?? '');
    }
  }

  static List<ContentBlock> listFromJson(dynamic raw) => raw is List
      ? raw
          .whereType<Map>()
          .map((m) => ContentBlock.fromJson(Map<String, dynamic>.from(m)))
          .toList()
      : <ContentBlock>[];
}

class TextBlock extends ContentBlock {
  const TextBlock({this.text = ''});
  final String text;
  @override
  Map<String, dynamic> toJson() => {'kind': 'text', 'text': text};
}

class ContactBlock extends ContentBlock {
  const ContactBlock({
    this.name = '',
    this.role = '',
    this.phone = '',
    this.email = '',
  });
  final String name, role, phone, email;
  @override
  Map<String, dynamic> toJson() =>
      {'kind': 'contact', 'name': name, 'role': role, 'phone': phone, 'email': email};
}

class LinkBlock extends ContentBlock {
  const LinkBlock({this.label = '', this.url = ''});
  final String label, url;
  @override
  Map<String, dynamic> toJson() => {'kind': 'link', 'label': label, 'url': url};
}

class Indizio {
  Indizio({
    required this.id,
    required this.code,
    required this.type,
    required this.title,
    this.summary,
    this.content = const [],
    this.locationId,
    this.locationName,
    this.locationAddress,
    this.visibility = IndizioVisibility.public,
    this.isPublished = false,
    this.updatedAt,
    this.myRole,
    this.canEdit = false,
  });

  final String id;
  final String code;
  final IndizioType type;
  final String title;
  final String? summary;
  final List<ContentBlock> content;
  final String? locationId;
  final String? locationName;
  final String? locationAddress;
  final IndizioVisibility visibility;
  final bool isPublished;
  final DateTime? updatedAt;
  final IndizioRole? myRole;
  final bool canEdit;

  factory Indizio.fromJson(Map<String, dynamic> j) {
    final loc = j['locations'];
    return Indizio(
      id: j['id'],
      code: j['code'],
      type: IndizioType.fromDb(j['type']),
      title: j['title'] ?? '',
      summary: j['summary'],
      content: ContentBlock.listFromJson(j['content']),
      locationId: j['location_id'],
      locationName: j['location_name'] ?? (loc is Map ? loc['name'] : null),
      locationAddress: j['location_address'] ?? (loc is Map ? loc['address'] : null),
      visibility: IndizioVisibility.fromDb(j['visibility']),
      isPublished: j['is_published'] == true,
      updatedAt: j['updated_at'] == null ? null : DateTime.tryParse(j['updated_at']),
      myRole: IndizioRole.fromDb(j['my_role']),
      canEdit: j['can_edit'] == true,
    );
  }
}

class Member {
  Member({required this.userId, required this.role, this.email, this.fullName});
  final String userId;
  final IndizioRole role;
  final String? email;
  final String? fullName;

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        userId: j['user_id'],
        role: IndizioRole.fromDb(j['role'])!,
        email: j['email'],
        fullName: j['full_name'],
      );
}

class LocationOption {
  LocationOption(this.id, this.name);
  final String id;
  final String name;
}

/// Liest einen Indizio-Code aus einem QR-Inhalt oder einer Eingabe:
/// `https://…/i/ABCD2345`, `INDIZIO:ABCD2345` oder `abcd2345`.
String? parseIndizioCode(String raw) {
  var s = raw.trim();
  final uri = Uri.tryParse(s);
  if (uri != null && uri.hasScheme && uri.pathSegments.length >= 2) {
    final i = uri.pathSegments.indexOf('i');
    if (i >= 0 && i + 1 < uri.pathSegments.length) s = uri.pathSegments[i + 1];
  }
  if (s.toUpperCase().startsWith('INDIZIO:')) s = s.substring(8);
  s = s.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  return RegExp(r'^[A-Z0-9]{4,32}$').hasMatch(s) ? s : null;
}

String qrPayloadFor(String code, String baseUrl) {
  if (baseUrl.isEmpty) return 'INDIZIO:$code';
  final b = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
  return '$b/i/$code';
}
