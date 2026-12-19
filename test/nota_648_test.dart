import 'dart:convert';

import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/widget/icona_ritiro.dart';
import 'package:docsparcels_app/widget/ritiro_mancante.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 648 e 648 V2: pop-up «Ritiro da prenotare» della home
http.Response _json(Object corpo) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> avviso({int id = 5600001, bool orari = true, bool ups = false, bool dopo11 = false}) => {
      'id': id, 'corriere': ups ? 'UPS' : 'SDA', 'servizio': ups ? 'Standard UPS' : 'Standard SDA', 'ups': ups,
      'da': {'nome': 'Ottica Prova', 'indirizzo': 'Via di Prova 12', 'citta': 'Roma'},
      'a': {'nome': 'Destinatario Prova', 'citta': 'Milano'},
      'collo': 'Scatola · 2,5 kg · 30×20×10 cm', 'altre': 1, 'dopo_11': dopo11, 'oggi': '2026-12-19', 'lingua': 'it',
      'giorni': [
        {'data': '2026-12-21', 'testo': 'lunedì 21.12.26'},
        {'data': '2026-12-22', 'testo': 'martedì 22.12.26'},
        {'data': '2026-12-23', 'testo': 'mercoledì 23.12.26'},
        {'data': '2026-12-24', 'testo': 'giovedì 24.12.26'},
      ],
      'orari': orari
          ? {
              'ritiro_ora_mattino_dalle': '09:00', 'ritiro_ora_mattino_alle': '13:00',
              'ritiro_ora_pomeriggio_dalle': '14:30', 'ritiro_ora_pomeriggio_alle': '18:00',
              'ritiro_ora_pronti_dalle': '09:00', 'ritiro_punto': 'Portineria', //
            }
          : <String, dynamic>{},
      'testi': {
        'titolo': 'Ritiro da prenotare',
        'testo': 'Hai una spedizione generata per la quale non hai ancora prenotato il ritiro. Lo prenoto io?',
        'testo_forte': 'non hai ancora prenotato il ritiro',
        'limite': 'Il ritiro si può prenotare al massimo entro 4 giorni lavorativi',
        'quando': 'Quando vuoi il ritiro?', 'altra_data': 'Altra data', 'orari': 'Orari del ritiro',
        'modifica': 'Modifica', 'non_ora': 'Non ora', 'prenota': 'Prenota il ritiro',
        'dopo_11': 'Le richieste dopo le 11 passano al giorno lavorativo successivo',
        'altre': 'Lo stesso ritiro vale anche per altre spedizioni con questo corriere: {n}',
        'da': 'Da', 'a': 'A', 'mattino': 'Mattino', 'pomeriggio': 'Pomeriggio', 'pronti': 'Pronti dalle',
        'punto': 'Punto di ritiro', 'dalle': 'dalle', 'alle': 'alle',
        'mancano': 'Scrivi tutti gli orari e il punto di ritiro', 'attendi': 'Attendi la risposta del corriere...',
        'ups': 'Con UPS il ritiro è a pagamento', 'prenotato': 'Ritiro prenotato', //
      },
    };

Widget casa({Brightness tema = Brightness.light}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: tema == Brightness.dark),
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Builder(
          builder: (c) => Scaffold(
              body: TextButton(onPressed: () => RitiroMancante.controlla(c), child: const Text('apri')))),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
  });

  final viste = <String>[];

  /// Il server finto: [avvisi] uno per volta, poi niente. Torna le richieste POST ricevute.
  Future<List<(String, Map<String, dynamic>)>> prova(
      WidgetTester tester, List<Map<String, dynamic>> avvisi, Future<void> Function() passi) async {
    final mandate = <(String, Map<String, dynamic>)>[];
    viste.clear();
    final coda = [...avvisi];
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await http.runWithClient(() async {
      await tester.pumpWidget(casa());
      await tester.tap(find.text('apri'));
      await tester.pumpAndSettle();
      await passi();
      // il pop-up rimasto aperto terrebbe occupato RitiroMancante nella prova dopo
      for (final e in find.byType(AlertDialog).evaluate().toList().reversed) {
        Navigator.of(e).pop();
        await tester.pumpAndSettle();
      }
    }, () => MockClient((r) async {
          if (r.method == 'POST') {
            // come il server: appena comparso non si ripropone (nota 648 V2)
            if (coda.isNotEmpty && r.url.path.endsWith('/visto')) coda.removeAt(0);
            if (r.url.path.endsWith('/visto')) {
              viste.add(r.url.path);
              return _json({'success': true});
            }
            mandate.add((r.url.path, jsonDecode(r.body) as Map<String, dynamic>));
            return _json({'success': true, 'prenotato': true, 'messaggio': 'È stata generata la prenotazione del ritiro n° P1'});
          }
          return _json({'success': true, 'data': coda.isEmpty ? null : coda.first});
        }));
    return mandate;
  }

  testWidgets('niente da prenotare: nessun pop-up', (tester) async {
    await prova(tester, [], () async => expect(find.byType(PopupRitiroMancante), findsNothing));
  });

  testWidgets('«Prenota il ritiro»: giorno e orari della rubrica, poi il numero', (tester) async {
    final mandate = await prova(tester, [avviso()], () async {
      expect(find.text('Ritiro da prenotare'), findsOneWidget);
      expect(find.byType(IconaRitiro), findsOneWidget);
      expect(find.text('MOS 560 0001 · Standard SDA'), findsOneWidget);
      await tester.tap(find.text('martedì\n22.12.26'));
      await tester.pump();
      await tester.tap(find.text('Prenota il ritiro'));
      await tester.pumpAndSettle();
      expect(find.textContaining('n° P1'), findsOneWidget);
      expect(find.text('Ritiro prenotato'), findsOneWidget);
    });
    expect(mandate.single.$1, '/cliente/api/spedizioni/5600001/prenota_ritiro');
    expect(mandate.single.$2, {
      'da_avviso': true, 'ritiro_data': '2026-12-22', 'ritiro_punto': 'Portineria', 'ritiro_ora_pronti_dalle': '09:00',
      'ritiro_ora_mattino_dalle': '09:00', 'ritiro_ora_mattino_alle': '13:00',
      'ritiro_ora_pomeriggio_dalle': '14:30', 'ritiro_ora_pomeriggio_alle': '18:00', //
    });
  });

  testWidgets('«Non ora»: arriva l\'altro corriere, poi basta', (tester) async {
    final mandate = await prova(tester, [avviso(), avviso(id: 5600009)], () async {
      await tester.tap(find.text('Non ora'));
      await tester.pumpAndSettle();
      expect(find.textContaining('MOS 560 0009'), findsOneWidget);
      await tester.tap(find.text('Non ora'));
      await tester.pumpAndSettle();
      expect(find.byType(PopupRitiroMancante), findsNothing);
    });
    expect(mandate, isEmpty);
    expect(viste, ['/cliente/api/ritiro_mancante/5600001/visto', '/cliente/api/ritiro_mancante/5600009/visto']);
  });

  testWidgets('senza orari in rubrica li chiede e non manda niente', (tester) async {
    final mandate = await prova(tester, [avviso(orari: false)], () async {
      expect(find.text('Punto di ritiro'), findsOneWidget);
      await tester.ensureVisible(find.text('Prenota il ritiro'));
      await tester.tap(find.text('Prenota il ritiro'));
      await tester.pumpAndSettle();
      expect(find.text('Scrivi tutti gli orari e il punto di ritiro'), findsOneWidget);
    });
    expect(mandate, isEmpty);
  });

  testWidgets('altra data e avviso delle 11', (tester) async {
    final mandate = await prova(tester, [avviso(dopo11: true)], () async {
      expect(find.textContaining('dopo le 11'), findsOneWidget);
      await tester.tap(find.text('Altra data'));
      await tester.pumpAndSettle();
      expect(find.text('Il ritiro si può prenotare al massimo entro 4 giorni lavorativi'), findsOneWidget);
      // il 28 e' oltre il limite: grigio, non si sceglie
      for (final g in ['23', '28']) {
        await tester.ensureVisible(find.text(g));
        await tester.tap(find.text(g));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('Prenota il ritiro'));
      await tester.tap(find.text('Prenota il ritiro'));
      await tester.pumpAndSettle();
    });
    expect(mandate.single.$2['ritiro_data'], '2026-12-23');
  });

  testWidgets('UPS: prima la conferma del ritiro a pagamento', (tester) async {
    final mandate = await prova(tester, [avviso(ups: true)], () async {
      await tester.tap(find.text('Prenota il ritiro'));
      await tester.pumpAndSettle();
      expect(find.text('Con UPS il ritiro è a pagamento'), findsOneWidget);
    });
    expect(mandate, isEmpty);
  });
}
