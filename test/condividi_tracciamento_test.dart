import 'package:flutter_test/flutter_test.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/condividi_tracciamento.dart';

/// Nota 527: il messaggio condiviso ha solo numero, stato, corriere e link alla pagina pubblica
void main() {
  test('messaggio in italiano con link alla pagina pubblica', () {
    final testo = testoTracciamento(Testi('it'), numero: '1Z999AA10123456784', stato: 'In consegna', vettore: 'UPS');
    expect(testo, contains('Numero di tracciamento: 1Z999AA10123456784'));
    expect(testo, contains('In consegna'));
    expect(testo, contains('UPS'));
    expect(testo, contains('https://www.docsparcels.com/ricerca?numero=1Z999AA10123456784'));
    expect(testo, isNot(contains('lang=')));
  });

  test('il nome di un fornitore non finisce nel messaggio', () {
    final testo = testoTracciamento(Testi('it'), numero: '12345678', stato: 'Partita', vettore: 'SpediamoPro');
    expect(testo.toLowerCase(), isNot(contains('spediamopro')));
    expect(vettorePubblico('Mondo Spedizioni'), '');
    expect(vettorePubblico(' DHL '), 'DHL');
  });

  test('nelle altre lingue il link porta alla pagina inglese del sito', () {
    expect(linkTracciamento('12345678', 'de'), 'https://www.docsparcels.com/tracking?numero=12345678');
  });
}
