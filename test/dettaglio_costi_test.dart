import 'package:flutter_test/flutter_test.dart';
import 'package:docsparcels_app/admin/fornitori.dart';

/// Nota 510 V24: voci del «Dettaglio costi» come il suggerimento delle card del gestionale
void main() {
  test('voci nel loro ordine, senza la riga TOTALE del fornitore', () {
    final voci = vociCosti({
      'breakdown': [
        {'descrizione': 'Nolo', 'importo': 20.5},
        {'name': 'Carburante', 'amount': '3.10'},
        {'descrizione': 'TOTALE', 'importo': 23.6},
      ]
    });
    expect(voci, [('Nolo', 20.5), ('Carburante', 3.10)]);
  });

  test('senza breakdown nessun dettaglio', () {
    expect(vociCosti({'prezzo': 12}), isEmpty);
    expect(vociCosti({'breakdown': []}), isEmpty);
  });
}
