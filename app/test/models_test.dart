import 'package:flutter_test/flutter_test.dart';
import 'package:indizio/src/models.dart';

void main() {
  group('parseIndizioCode', () {
    test('liest Code aus URL, Präfix und Eingabe', () {
      expect(parseIndizioCode('https://indizio.example.com/i/ABCD2345'), 'ABCD2345');
      expect(parseIndizioCode('INDIZIO:ABCD2345'), 'ABCD2345');
      expect(parseIndizioCode(' abcd-2345 '), 'ABCD2345');
    });

    test('lehnt Unsinn ab', () {
      expect(parseIndizioCode(''), isNull);
      expect(parseIndizioCode('https://example.com/'), isNull);
      expect(parseIndizioCode('a b ?'), isNull);
    });
  });

  test('qrPayloadFor mit und ohne Basis-URL', () {
    expect(qrPayloadFor('ABCD2345', ''), 'INDIZIO:ABCD2345');
    expect(qrPayloadFor('ABCD2345', 'https://x.de/'), 'https://x.de/i/ABCD2345');
    expect(parseIndizioCode(qrPayloadFor('ABCD2345', 'https://x.de')), 'ABCD2345');
  });

  test('Inhaltsblöcke überstehen JSON-Rundreise', () {
    final blocks = [
      const TextBlock(text: 'Ruhezeiten 22–6 Uhr'),
      const ContactBlock(name: 'Hausmeister Meier', phone: '0123 456'),
      const LinkBlock(label: 'Hausordnung', url: 'https://example.com/ho.pdf'),
    ];
    final back = ContentBlock.listFromJson(blocks.map((b) => b.toJson()).toList());
    expect(back.map((b) => b.toJson()), blocks.map((b) => b.toJson()));
  });

  test('Indizio.fromJson aus get_indizio_by_code', () {
    final i = Indizio.fromJson({
      'id': 'x',
      'code': 'ABCD2345',
      'type': 'key',
      'title': 'Schlüssel Keller',
      'content': [],
      'visibility': 'members',
      'is_published': true,
      'my_role': 'manager',
      'can_edit': true,
      'location_name': 'Musterstr. 1',
    });
    expect(i.type, IndizioType.key);
    expect(i.visibility, IndizioVisibility.members);
    expect(i.myRole, IndizioRole.manager);
    expect(i.canEdit, isTrue);
    expect(i.locationName, 'Musterstr. 1');
  });
}
