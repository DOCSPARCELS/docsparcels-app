import 'package:flutter_test/flutter_test.dart';

import 'package:docsparcels_app/admin/fornitori.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/avviso_cellulare.dart';

/// Nota 623 V2: il fisso passa (il cellulare e' obbligatorio solo col point, lo chiede il server);
/// sui servizi Point il prezzo della rete piu' cara e' la differenza di costo.
void main() {
  final t = Testi('it');
  bool blocca(String n, String sezione) =>
      cellulariBloccanti(cellulareSezione(n, 'IT', t, sezione: sezione)).isNotEmpty;

  test('telefono fisso: passa sul mittente e sul destinatario', () {
    expect(blocca('069571086', 'mitt'), isFalse);
    expect(blocca('069571086', 'dest'), isFalse);
    expect(cellulareSezione('06 9571086', 'IT', t, sezione: 'mitt'), isEmpty);
  });

  test('cellulare: il controllo 9-10 cifre resta su mittente e destinatario', () {
    expect(blocca('33920729', 'mitt'), isTrue);
    expect(blocca('33920729441', 'dest'), isTrue);
    expect(blocca('3392072944', 'mitt'), isFalse);
  });

  test('point: differenza di costo; altri servizi: regola 621 V2', () {
    // totale 30, costo minimo 10, costo scelto 15
    expect(ElencoServiziFornitori.ricaricoPer(811, 30, 10, 15), 5);
    expect(ElencoServiziFornitori.ricaricoPer('14', 30, 10, 15), 5);
    expect(ElencoServiziFornitori.ricaricoPer(1, 30, 10, 15), 15);
    expect(ElencoServiziFornitori.ricaricoPer(811, 30, 10, 9), 0);
  });
}
