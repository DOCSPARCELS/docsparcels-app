import 'package:flutter_test/flutter_test.dart';

import 'package:docsparcels_app/widget/servizio_card.dart';

/// Nota 561: scritta del picco stagionale nel box del servizio e nel riepilogo.
void main() {
  String t(String k) => k == 'picco_stagionale' ? 'Picco stagionale' : k;
  String euro(num v) => '€ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  test('con il picco: percentuale senza decimali inutili e importo', () {
    expect(scrittaPicco({'picco_stagionale': 3.75, 'picco_percentuale': 10.0}, t, euro), 'Picco stagionale +10%: € 3,75');
    expect(scrittaPicco({'picco_stagionale': 1.2, 'picco_percentuale': 7.5}, t, euro), 'Picco stagionale +7,5%: € 1,20');
    expect(etichettaPicco({'picco_stagionale': 1, 'picco_percentuale': 100}, t), 'Picco stagionale +100%');
  });

  test('senza picco, o server che non lo manda: niente scritta', () {
    expect(scrittaPicco({'picco_stagionale': 0, 'picco_percentuale': 0}, t, euro), isNull);
    expect(scrittaPicco({}, t, euro), isNull);
  });
}
