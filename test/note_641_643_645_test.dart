import 'dart:convert';

import 'package:docsparcels_app/admin/assistente.dart';
import 'package:docsparcels_app/admin/home_staff.dart';
import 'package:docsparcels_app/admin/ritiri_staff.dart';
import 'package:docsparcels_app/admin/testi_admin.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/servizi/misura.dart';
import 'package:docsparcels_app/servizi/voce.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Note 641 (Assistente), 643 (misura della scatola) e 645 (Ritiri dello staff)
http.Response _json(Object corpo, [int stato = 200]) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), stato,
    headers: {'content-type': 'application/json; charset=utf-8'});

const _canaleMisura = MethodChannel('docsparcels/misura');

void _telefonoMisura(WidgetTester? tester, {required bool puo}) {
  MisuraScatola.dimentica();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      _canaleMisura, (c) async => c.method == 'stato' ? {'disponibile': puo, 'lidar': puo} : 'ok');
}

Map<String, dynamic> _ritiro({bool prenotabile = true}) => {
      'id': 7, 'data': '2026-12-21', 'stato': prenotabile ? 'Da prenotare' : 'Prenotato', 'prenotabile': prenotabile,
      'nome': 'Ottica Ferri', 'codice_cliente': '014', 'indirizzo': 'Via Garibaldi 21', 'cap': '20121', 'citta': 'Milano',
      'vettore': 'DHL', 'fascia': '09:00–13:00', 'prenotazione': prenotabile ? '' : 'CBJ123',
      'colli': [{'peso': 2.5, 'lunghezza': 30, 'larghezza': 20, 'altezza': 10}],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
    ConversazioneAssistente.azzera();
    MisuraScatola.dimentica();
  });

  test('643: i testi della misura ci sono in tutte le lingue', () {
    for (final lingua in ['it', 'en', 'es', 'fr', 'de']) {
      for (final k in ['misura', 'misura_titolo', 'misura_muovi', 'misura_trovate',
        for (final n in const ['fotocamera', 'passo1', 'passo2', 'passo3', 'passo4', 'vicino', 'lontano', 'dall_alto', 'di_lato', 'spigolo',
          'squadra', 'spostati', 'non_riesco', 'non_supportata', 'segna', 'indietro', 'scrivi', 'torna']) 'misura_$n',
        'misura_lunghezza', 'misura_larghezza', 'misura_altezza', 'misura_usa', 'misura_rifai', 'misura_correggi',
        'misura_installa', 'misura_non_riuscita']) {
        expect(Testi.chiavi(lingua), contains(k), reason: lingua);
      }
    }
  });

  group('641, voce', () {
    test('la migliore voce italiana', () {
      final voci = [
        {'name': 'Samantha', 'locale': 'en-US', 'quality': 'premium', 'identifier': 'x'},
        {'name': 'Eddy', 'locale': 'it-IT', 'quality': 'default', 'identifier': 'com.apple.eloquence.it-IT.Eddy'},
        {'name': 'Alice', 'locale': 'it-IT', 'quality': 'default', 'identifier': 'a'},
        {'name': 'Federica', 'locale': 'it-IT', 'quality': 'enhanced', 'identifier': 'f'},
      ];
      expect(Voce.migliore(voci)!['name'], 'Federica');
      expect(Voce.migliore([...voci, {'name': 'Emma', 'locale': 'it-IT', 'quality': 'premium', 'identifier': 'e'}])!['name'], 'Emma');
      expect(Voce.migliore(voci.take(3).toList())!['name'], 'Alice');
      expect(Voce.migliore(voci.take(1).toList()), null);
      expect(
          Voce.migliore([
            {'name': 'rete', 'locale': 'it-IT', 'quality': 'high', 'network_required': '1'},
            {'name': 'locale', 'locale': 'it-IT', 'quality': 'high', 'network_required': '0'},
          ])!['name'],
          'locale');
    });
    test('date e importi come si dicono', () {
      expect(Voce.perLaVoce('Ritiro il 21.12.26, prezzo € 25,49'), 'Ritiro il 21 dicembre, prezzo 25 euro e 49');
      expect(Voce.perLaVoce('Totale € 1.200,00'), 'Totale 1200 euro');
      expect(Voce.perLaVoce('Costa € 30.'), isNot(contains('€')));
    });
  });

  test('641: solo foto e PDF, dal contenuto', () {
    expect(Allegato.da('x.txt', Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2]))!.tipo, 'image/jpeg');
    expect(Allegato.da('a.pdf', Uint8List.fromList(utf8.encode('%PDF-1.4 x')))!.tipo, 'application/pdf');
    expect(Allegato.da('a.pdf', Uint8List.fromList(utf8.encode('<html></html>'))), null);
  });

  testWidgets('641: riepilogo con Sì e No, la conferma porta il codice della card', (tester) async {
    // nota 650: anche sull'iPhone SE, 320 punti
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(320 * 3, 568 * 3);
    addTearDown(tester.view.reset);
    final mandati = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: SchermataAssistente()));
      await tester.enterText(find.byType(TextField), 'Genera la richiesta 555 8716');
      await tester.tap(find.byTooltip(TestiAdmin.t('invia')));
      await tester.pumpAndSettle();
      expect(find.text('Ecco il riepilogo. La genero?'), findsOneWidget);
      expect(find.text('555 8716'), findsOneWidget);
      expect(find.text('€ 25,49'), findsOneWidget);
      await tester.tap(find.text('Sì, genera'));
      await tester.pumpAndSettle();
    }, () => MockClient((r) async {
          final c = (jsonDecode(r.body) as Map).cast<String, dynamic>();
          mandati.add(c);
          return _json({'success': true, 'data': {
            'conversazione': 5, 'turno': c['turno'],
            'testo': c['azione'] == 'si' ? 'Fatto.' : 'Ecco il riepilogo. La genero?',
            'scheda': c['azione'] == 'si' ? null : {
              'tipo': 'conferma', 'id': 'ABCD1234', 'titolo': 'Genera la spedizione', 'mos': '555 8716',
              'si': 'Sì, genera', 'no': 'No',
              'campi': [{'etichetta': 'Prezzo', 'valore': '€ 25,49', 'meta': true}],
            }}});
        }));
    expect(mandati.length, 2);
    expect(mandati[0]['conversazione'], null);
    expect((mandati[1]['azione'], mandati[1]['conferma'], mandati[1]['conversazione']), ('si', 'ABCD1234', 5));
    expect(mandati[0]['turno'], isNot(mandati[1]['turno']));
    expect(find.text('Fatto.'), findsOneWidget);
    expect(find.text('No'), findsNothing); // la card gia' decisa non si tocca piu'
  });

  testWidgets('641: rete caduta, la risposta si chiede di nuovo senza rimandare il messaggio', (tester) async {
    final chiamate = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: SchermataAssistente()));
      await tester.enterText(find.byType(TextField), 'ciao');
      await tester.tap(find.byTooltip(TestiAdmin.t('invia')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    }, () => MockClient((r) async {
          chiamate.add('${r.method} ${r.url.path.split('/').take(6).join('/')}');
          if (r.method == 'POST') throw Exception('TimeoutException');
          return chiamate.length < 3
              ? _json({'success': true, 'data': {'in_corso': true}})
              : _json({'success': true, 'data': {'conversazione': 9, 'testo': 'Eccomi.'}});
        }));
    expect(chiamate.where((c) => c.startsWith('POST')).length, 1);
    expect(find.text('Eccomi.'), findsOneWidget);
    expect(ConversazioneAssistente.id, 9);
  });

  testWidgets('641: card delle misure, «Misura la scatola» solo dove si può', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    for (final puo in [false, true]) {
      _telefonoMisura(tester, puo: puo);
      await tester.pumpWidget(MaterialApp(
          key: ValueKey(puo),
          locale: const Locale('it'),
          supportedLocales: const [Locale('it')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
              body: SchedaAssistente(
                  scheda: const {'tipo': 'misure', 'titolo': 'Nuova spedizione', 'mos': 'Italia',
                    'campi': [{'etichetta': 'Misure', 'valore': 'da indicare', 'manca': true}]},
                  attiva: true, conferma: () {}, rifiuta: () {}, misura: () {}, scriviMisure: () {}))));
      await tester.pumpAndSettle();
      expect(find.text('Misura la scatola'), puo ? findsOneWidget : findsNothing);
      expect(find.textContaining('non può misurare con la fotocamera'), puo ? findsNothing : findsOneWidget);
      expect(find.text('Scrivi misure'), findsOneWidget);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  group('645', () {
    testWidgets('card: «Prenota» solo sui ritiri da prenotare', (tester) async {
      for (final si in [true, false]) {
        await tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: SingleChildScrollView(
                    child: CardRitiroStaff(ritiro: _ritiro(prenotabile: si), apri: () {}, prenota: () {})))));
        await tester.pumpAndSettle();
        expect(find.text('Prenota'), si ? findsOneWidget : findsNothing);
      }
    });
    testWidgets('elenco: i quattro filtri, e senza permesso niente «Nuovo ritiro»', (tester) async {
      final chiesti = <String>[];
      var puo = true;
      Future<void> apri() => http.runWithClient(() async {
            await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: const SchermataRitiriStaff()));
            await tester.pumpAndSettle();
          }, () => MockClient((r) async {
                chiesti.add(r.url.queryParameters['quando']!);
                return _json({'success': true, 'data': {'ritiri': [_ritiro()], 'pagina': 1, 'pagine': 1, 'totale': 1, 'puo_prenotare': puo}});
              }));
      await apri();
      for (final f in ['Oggi', 'Domani', 'Tutti']) {
        expect(find.text(f), findsOneWidget);
      }
      expect(find.text('+ Nuovo ritiro'), findsOneWidget);
      puo = false;
      await apri();
      expect(find.text('+ Nuovo ritiro'), findsNothing);
      expect(chiesti, isNotEmpty);
    });
    test('641 V2: home dello staff, due righe da tre', () {
      final voci = HomeStaff.voci(
          const {'nuova_spedizione': true, 'preventivo': true, 'spedizioni': true, 'da_confermare': true, 'ritiri': true});
      expect([for (final v in voci) v.$2], ['Spedisci', 'Calcola', 'Ritiri', 'Spedizioni', 'Preventivi', 'Incomplete']);
      // «Genera» spento: niente Spedisci
      expect([for (final v in HomeStaff.voci(const {'preventivo': true, 'ritiri': true})) v.$2], ['Calcola', 'Ritiri', 'Preventivi']);
    });
  });
}
