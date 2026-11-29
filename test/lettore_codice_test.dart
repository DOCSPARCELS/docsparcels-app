// Nota 434 V28: numero letto dal QR col MOS o dal codice a barre del corriere
import 'package:flutter_test/flutter_test.dart';
import 'package:docsparcels_app/widget/lettore_codice.dart';

void main() {
  test('QR di Doc\'s & Parcels: il MOS dal link del tracciamento', () {
    expect(LettoreCodice.numeroDa('https://my.docsparcels.com/traccia?numero=5557478'), '5557478');
  });
  test('codice a barre del corriere: il numero così com\'è', () {
    expect(LettoreCodice.numeroDa(' 1Z999AA10123456784 '), '1Z999AA10123456784');
  });
  test('un altro indirizzo non è una spedizione', () {
    expect(LettoreCodice.numeroDa('https://www.esempio.it/pagina'), isNull);
  });
}
