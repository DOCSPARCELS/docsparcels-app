import 'dart:convert';

import 'package:docsparcels_app/admin/modifica_incompleta.dart';
import 'package:docsparcels_app/admin/notifiche_staff.dart';
import 'package:docsparcels_app/config.dart';
import 'package:docsparcels_app/servizi/api.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/servizi/notifiche.dart';
import 'package:docsparcels_app/widget/cornice.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 638: tastiera con «Fine», «Torna al riepilogo» raggiungibile, campanella dell'admin,
/// client Google e versione dell'app vera invariati.
Widget _app(Widget schermata) => MaterialApp(
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, figlio) => CorniceApp(child: figlio!),
      home: schermata,
    );

void _tastiera(WidgetTester tester, double altezza) {
  tester.view.viewInsets = FakeViewPadding(bottom: altezza * tester.view.devicePixelRatio);
}

/// iPhone 390x844
void _telefono(WidgetTester tester) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  addTearDown(tester.view.reset);
}

http.Response _json(Object corpo) =>
    http.Response.bytes(utf8.encode(jsonEncode(corpo)), 200, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'chiave_app': 'x'});
    await ArchivioChiave.leggi(); // la prima lettura guarda un file: va fatta fuori dal tempo finto delle prove
  });

  test('senza le opzioni di Codemagic resta l app vera', () {
    expect(Config.prova, false);
    expect(Config.versione, '0.1.0');
    expect(Config.indirizzo, 'https://my.docsparcels.com');
    expect(Config.googleClientIos, startsWith('597046259972-lp3jsmugv9dgqmfd7ueq380tehpmfirc'));
  });

  testWidgets('iPhone: «Fine» sopra la tastiera la chiude', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    _telefono(tester);
    await tester.pumpWidget(_app(const Scaffold(body: TextField(keyboardType: TextInputType.phone))));
    expect(find.text('Fine'), findsNothing);
    await tester.tap(find.byType(TextField));
    _tastiera(tester, 336);
    await tester.pump();
    expect(find.text('Fine'), findsOneWidget);
    expect(tester.getRect(find.text('Fine')).bottom, lessThanOrEqualTo(844 - 336));
    expect(tester.testTextInput.isVisible, true);
    await tester.tap(find.text('Fine'));
    await tester.pump();
    expect(tester.testTextInput.isVisible, false);
    expect(find.text('Fine'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('tocco fuori dal campo chiude, un altro campo e un pulsante funzionano', (tester) async {
    _telefono(tester);
    var premuto = 0;
    await tester.pumpWidget(_app(Scaffold(
        body: Column(children: [
      const TextField(key: Key('a')),
      const TextField(key: Key('b'), keyboardType: TextInputType.number),
      ElevatedButton(onPressed: () => premuto++, child: const Text('Vai')),
      const Expanded(child: Center(child: Text('vuoto'))),
    ]))));
    await tester.tap(find.byKey(const Key('a')));
    _tastiera(tester, 300);
    await tester.pump();
    expect(find.text('Fine'), findsNothing); // Android ha gia' il suo tasto
    await tester.tap(find.byKey(const Key('b')));
    await tester.pump();
    expect(tester.testTextInput.isVisible, true);
    await tester.tap(find.text('Vai'));
    await tester.pump();
    expect(premuto, 1);
    await tester.tap(find.text('vuoto'));
    await tester.pump();
    expect(tester.testTextInput.isVisible, false);
  });

  testWidgets('bozza dal riepilogo: «Torna al riepilogo» resta sopra tastiera e «Fine»', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    _telefono(tester);
    await http.runWithClient(() async {
      await tester.pumpWidget(_app(const SchermataModificaIncompleta(spedizioneId: 1, sezione: 'dest')));
      await tester.pumpAndSettle();
      final indirizzo = find.widgetWithText(TextField, 'Via Prova 12');
      expect(indirizzo, findsOneWidget);
      await tester.tap(indirizzo);
      _tastiera(tester, 336);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(indirizzo).textInputAction, TextInputAction.done);
      final pulsante = tester.getRect(find.text('Torna al riepilogo'));
      expect(pulsante.bottom, lessThan(844 - 336 - CorniceApp.altezzaFine));
      expect(find.text('Torna al riepilogo').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Fine'));
      _tastiera(tester, 0);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, false);
    },
        () => MockClient((r) async => _json({
              'success': true,
              'data': {
                for (final l in ['mitt', 'dest'])
                  l: {'societa': 'Prova', 'indirizzo': 'Via Prova 12', 'cap': '00185', 'citta': 'Roma', 'provincia': 'RM'},
                'colli': [],
              }
            })));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('campanella dell admin: non lette, filtri, tocco segna letta', (tester) async {
    _telefono(tester);
    Api.staff = true;
    addTearDown(() => Api.staff = false);
    final chiamate = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(_app(const SchermataNotificheStaff()));
      await tester.pumpAndSettle();
      expect(find.text('Richiesta preventivo da Prova'), findsOneWidget);
      expect(find.text('19.12.26 · 11:51 · Spedizioni'), findsOneWidget);
      expect(find.text('Tutte (2)'), findsOneWidget);
      expect(Notifiche.nonLette.value, 2);
      await tester.tap(find.text('Ricarica')); // niente da aprire nell'app
      await tester.pump();
      expect(Notifiche.nonLette.value, 1);
      expect(find.text('Questa notifica si apre dal gestionale.'), findsOneWidget);
      expect(chiamate.last, 'POST /app/api/admin/notifiche/lette {"tipo":"richiesta_ricarica","spedizione_id":8}');
      await tester.drag(find.text('Tutte (1)'), const Offset(-250, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Autogenerate'));
      await tester.pumpAndSettle();
      expect(chiamate.last, contains('gruppo=autogenerate'));
    },
        () => MockClient((r) async {
              chiamate.add('${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''} ${r.body}');
              if (r.method == 'POST') return _json({'success': true, 'data': {'segnate': 1}});
              return _json({
                'success': true,
                'data': {
                  'non_lette': 2,
                  'pagina': 1,
                  'pagine': 1,
                  'totale': 2,
                  'gruppi': [
                    {'gruppo': 'spedizioni', 'totale': 2, 'non_lette': 2},
                    {'gruppo': 'autogenerate', 'totale': 0, 'non_lette': 0},
                  ],
                  'notifiche': [
                    {'tipo': 'richiesta_cliente', 'spedizione_id': 7, 'titolo': 'Richiesta preventivo da Prova', 'descrizione': 'Roma → Milano',
                      'data': '2026-12-19 11:51:33', 'letta': false, 'gruppo': 'spedizioni', 'apre': {'tipo': 'richiesta', 'id': 7}},
                    {'tipo': 'richiesta_ricarica', 'spedizione_id': 8, 'titolo': 'Ricarica', 'descrizione': '',
                      'data': '2026-12-19 10:00:00', 'letta': false, 'gruppo': 'spedizioni', 'apre': null},
                  ],
                }
              });
            }));
  });
}
