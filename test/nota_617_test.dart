import 'package:flutter_test/flutter_test.dart';

import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/avviso_cellulare.dart';

/// Nota 617 V3: controllo del cellulare del destinatario, per qualunque servizio.
void main() {
  final t = Testi('it');
  bool blocca(String n, [String naz = 'IT']) => cellulariBloccanti(cellulareDestinatario(n, naz, t)).isNotEmpty;
  bool nove(String n) => cellulareDestinatario(n, 'IT', t).any((m) => m['solo_avviso'] == true);

  test('Italia: cellulare di 8 cifre, 11 cifre o lungo blocca; il fisso passa (nota 623 V2)', () {
    expect(blocca('33920729'), isTrue);
    expect(blocca('33920729441'), isTrue);
    expect(blocca('339207294412345'), isTrue);
    expect(blocca('0677203074'), isFalse);
  });

  test('Italia: 9 cifre avverte senza bloccare, 10 cifre e +39 vanno bene', () {
    expect(blocca('339207294'), isFalse);
    expect(nove('339207294'), isTrue);
    expect(cellulareDestinatario('3392072944', 'IT', t), isEmpty);
    expect(cellulareDestinatario('+39 339 2072944', 'IT', t), isEmpty);
    expect(cellulareDestinatario('', 'IT', t), isEmpty);
  });

  test('estero: da 6 a 15 cifre', () {
    expect(blocca('0612345678', 'FR'), isFalse);
    expect(blocca('12345', 'FR'), isTrue);
    expect(blocca('1234567890123456', 'FR'), isTrue);
  });

  test("l'avviso arancione mostra il numero scritto", () {
    final v = cellulareDestinatario('33920729', 'IT', t).first;
    expect('${v['avviso']}', contains('33920729'));
  });
}
