import 'package:flutter_test/flutter_test.dart';
import 'package:docsparcels_app/admin/fornitori.dart';
import 'package:docsparcels_app/servizi/api.dart';

/// Nota 623: regola 621 V2 sulle card dei fornitori, errori del server senza HTML, campo da correggere
void main() {
  test('ricarico 621 V2: stessa percentuale di guadagno del piu\' economico', () {
    // totale 20 col costo 8; card da 10 -> 20 x 10 / 8 = 25, cioe' +5 (non +2 della differenza)
    expect(ElencoServiziFornitori.ricarico621(20, 8, 10), 5);
    expect(ElencoServiziFornitori.ricarico621(11.92, 4.68, 12.5), closeTo(19.93, 0.01));
    // non piu' cara, o dati mancanti: niente
    expect(ElencoServiziFornitori.ricarico621(20, 8, 8), 0);
    expect(ElencoServiziFornitori.ricarico621(20, 8, 7), 0);
    expect(ElencoServiziFornitori.ricarico621(0, 8, 10), 0);
    expect(ElencoServiziFornitori.ricarico621(20, 0, 10), 0);
  });

  test('errore del server mostrato pulito, senza HTML', () {
    expect(testoPulito('<b>Provincia</b> non valida<br>Scrivi la sigla &amp; riprova'),
        'Provincia non valida\nScrivi la sigla & riprova');
    expect(testoPulito('<style>p{color:red}</style><p>Errore</p>'), 'Errore');
  });

  test('dal messaggio di errore il campo da correggere', () {
    expect(SchermataFornitori.campoDaErrore('Provincia destinatario non valida: IDF'), 'dest_provincia');
    expect(SchermataFornitori.campoDaErrore('CAP mittente mancante'), 'mitt_cap');
    expect(SchermataFornitori.campoDaErrore('Errore generico del corriere'), isNull);
  });
}
