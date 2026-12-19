import 'dart:convert';

import 'package:docsparcels_app/schermate/dettaglio_spedizione.dart';
import 'package:docsparcels_app/schermate/le_mie_spedizioni.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 652: stati «Richiesta eliminazione» e «In richiesta» come sul sito
http.Response _json(Object corpo) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

const testi = {
  'elim_conferma': 'Vuoi eliminare?',
  'elim_richiesta_inviata': 'Richiesta inviata',
  'stato_richiesta_elim': 'Richiesta eliminazione',
};

Map<String, dynamic> riga(int id, String tipo, String stato, {String? elimina, bool richiesta = false}) => {
      'id': id, 'mos': id, 'tipo': tipo, 'stato': stato, 'colore': '#1A6B3C', 'data': '19.12.26',
      'mittente': 'Prova', 'destinatario': 'Arrivo', 'mitt_citta': 'Roma', 'dest_citta': 'Milano',
      'servizio': 'Standard SDA', 'vettore': 'SDA', 'consegnata': false, 'totale': 10.0,
      'elimina': elimina, 'eliminazione_richiesta': richiesta, //
    };

Widget casa(Widget figlio) => MaterialApp(
      theme: Stile.tema(scuro: false),
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: figlio,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
  });

  Future<List<String>> prova(WidgetTester tester, Widget schermata, Future<void> Function() passi) async {
    final mandate = <String>[];
    tester.view.physicalSize = const Size(375 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(casa(schermata));
      await tester.pumpAndSettle();
      await passi();
    }, () => MockClient((r) async {
          final p = r.url.path;
          if (r.method == 'POST') mandate.add(p);
          if (p.contains('le_mie_spedizioni')) {
            return _json({'success': true, 'data': {
              'spedizioni': [
                riga(5600001, 'spedizione', 'Etichetta creata', elimina: 'richiesta'),
                riga(5600002, 'spedizione', 'Richiesta eliminazione', richiesta: true),
                riga(5600003, 'richiesta', 'In richiesta', elimina: 'bozza'),
              ],
              'pagina': 1, 'pagine': 1, 'totale': 3, 'testi_eliminazione': testi, //
            }});
          }
          if (p.contains('anteprima')) {
            return _json({'success': true, 'data': {
              'id': 5600002, 'data': '19.12.26', 'stato': 'Richiesta eliminazione', 'generata': true,
              'colli': [], 'mitt': {'societa': 'Prova'}, 'dest': {'societa': 'Arrivo'},
              'elimina': null, 'eliminazione_richiesta': true, 'testi_eliminazione': testi, //
            }});
          }
          return _json({'success': true, 'data': {}, 'messaggio': 'Richiesta inviata'});
        }));
    return mandate;
  }

  testWidgets('elenco: stati come il sito, e dopo la richiesta lo stato cambia subito', (tester) async {
    final mandate = await prova(tester, const SchermataLeMieSpedizioni(), () async {
      expect(find.text('Etichetta creata'), findsOneWidget);
      expect(find.text('Richiesta eliminazione'), findsOneWidget);
      expect(find.text('In richiesta'), findsOneWidget);
      expect(find.text('In lavorazione'), findsNothing);
      final colore = tester.widget<Text>(find.text('Richiesta eliminazione')).style!.color;
      expect(colore, tester.widget<Text>(find.text('In richiesta')).style!.color);
      await tester.drag(find.text('Etichetta creata'), const Offset(-360, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Elimina')));
      await tester.pumpAndSettle();
      expect(find.text('Richiesta inviata'), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)));
      await tester.pumpAndSettle();
      expect(find.text('Richiesta eliminazione'), findsNWidgets(2));
      expect(find.text('Etichetta creata'), findsNothing);
    });
    expect(mandate, ['/cliente/api/richiedi_eliminazione/5600001']);
  });

  testWidgets('dettaglio: stato in arancione, niente pulsante Elimina', (tester) async {
    await prova(tester, const SchermataDettaglioSpedizione(id: 5600002), () async {
      expect(find.text('Richiesta eliminazione'), findsOneWidget);
      expect(find.text('Elimina'), findsNothing);
    });
  });
}
