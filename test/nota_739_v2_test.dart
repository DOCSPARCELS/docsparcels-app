import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:docsparcels_app/schermate/nuova_spedizione.dart';
import 'package:docsparcels_app/servizi/api.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/un_tocco.dart';

/// Nota 739 V2: un tocco, un passo. Con il server lento un doppio (o triplo) tocco su «Avanti»
/// faceva due passi: si saltava la pagina dei colli e la richiesta partiva senza colli.
/// Schermata vera, server finto lento; si contano i salvataggi della bozza e si guarda il passo.
final chiamate = <String>[];

/// Ritardo del server finto (controllo CAP/citta' e salvataggio della bozza)
var lento = const Duration(seconds: 2);

/// La rete cade al prossimo salvataggio della bozza
var reteGiu = false;

/// Il server rifiuta l'invio coi colli incompleti (nota 739 punto 1)
var rifiutaColli = false;

/// Colli della bozza ripresa
var colliBozza = <Map<String, dynamic>>[];

const nazioni = [
  {'codice': 'IT', 'nome': 'Italia', 'cap_obbligatorio': true},
];

http.Response ok(Object dati) => http.Response.bytes(utf8.encode(jsonEncode(dati)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> lato(String pre, String societa, String cap, String citta) => {
      '${pre}_societa': societa,
      '${pre}_contatto': 'Mario Rossi',
      '${pre}_indirizzo': 'Via Roma 1',
      '${pre}_cap': cap,
      '${pre}_citta': citta,
      '${pre}_provincia': citta == 'Roma' ? 'RM' : 'MI',
      '${pre}_telefono': '3331234567',
      '${pre}_email': 'prova@esempio.it',
      '${pre}_codice_nazione': 'IT',
    };

http.Client server() => MockClient((r) async {
      final p = r.url.path;
      chiamate.add('${r.method} $p');
      if (p.endsWith('/api/nazioni/elenco')) return ok({'success': true, 'data': nazioni});
      if (p.endsWith('/api/nazioni/ue')) {
        return ok({'success': true, 'data': {'codici': ['IT'], 'territori_da_cap': {}, 'festivi': []}});
      }
      if (p.endsWith('/nuova_spedizione/dati')) {
        return ok({
          'success': true,
          'data': {
            'mittente': {
              'societa': 'Prova Srl', 'contatto': 'Mario Rossi', 'indirizzo': 'Via Roma 1', 'cap': '00184',
              'citta': 'Roma', 'provincia': 'RM', 'telefono': '3331234567', 'email': 'prova@esempio.it',
              'codice_nazione': 'IT',
            },
            'imballaggi': [{'id': 3, 'nome': 'Scatola'}],
            'tipologie': [{'id': 1, 'codice': 'DOCS', 'nome': 'Documenti'}, {'id': 2, 'codice': 'MERCE', 'nome': 'Merce'}],
            'motivi_esportazione': [],
            'prima_data_spedizione': '2026-12-29',
          }
        });
      }
      if (p.contains('/cliente/api/bozze/') && p.endsWith('/dati')) {
        return ok({
          'success': true,
          'data': {
            'bozza': {
              ...lato('mitt', 'Prova Srl', '00184', 'Roma'),
              ...lato('dest', 'Arrivo Spa', '20123', 'Milano'),
              'descrizione_contenuto': 'Libri',
              'residenziale_radio': '0',
              'ritiro_scelta': 'no',
            },
            'colli': colliBozza,
          }
        });
      }
      if (p.endsWith('/api/nazioni/cap-citta')) {
        await Future.delayed(lento);
        return ok({'success': true, 'data': {'ok': true, 'tipo': '', 'messaggio': '', 'avviso': ''}});
      }
      if (p.endsWith('/api/nazioni/cellulari')) return ok({'success': true, 'data': []});
      if (p.endsWith('/cliente/api/calcola')) {
        return ok({
          'success': true,
          'servizi': [
            {'id': 1, 'nome': 'Express', 'tariffa': 10, 'totale': 12.2, 'colore': '#00a000'},
          ],
        });
      }
      if (p.endsWith('/salva_bozza_spedizione')) {
        await Future.delayed(lento);
        if (reteGiu) {
          reteGiu = false;
          throw const SocketException('rete giu');
        }
        return ok({'success': true, 'data': {'spedizione_id': 99, 'mos': '559 0001', 'prezzo': {}}});
      }
      if (p.endsWith('/contatti/aggiungi-da-spedizione')) {
        await Future.delayed(lento);
        return ok({'success': true, 'data': {}});
      }
      if (p.contains('/opzioni_pagamento/')) return ok({'success': true, 'data': {}});
      if (p.endsWith('/invia_spedizione')) {
        await Future.delayed(lento);
        if (rifiutaColli) {
          return http.Response.bytes(
              utf8.encode(jsonEncode({
                'success': false,
                'error': 'Compila i campi obbligatori: Colli 1: Lun (cm)',
                'dati_incompleti': true,
                'colli_incompleti': true,
              })),
              400,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }
        return ok({'success': true, 'nuova_id': 100});
      }
      return ok({'success': true, 'data': {}});
    });

Widget app(Widget home, {String lingua = 'it'}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: false),
      locale: Locale(lingua),
      supportedLocales: [for (final l in Testi.lingue) Locale(l)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );

int quante(String fine) => chiamate.where((c) => c.endsWith(fine)).length;

int salvataggi() => chiamate.where((c) => c.endsWith('/salva_bozza_spedizione')).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final montserrat = FontLoader('Montserrat');
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      montserrat.addFont(rootBundle.load('assets/font/Montserrat-$p.ttf'));
    }
    await montserrat.load();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'chiave_app': 'prova'});
    await ArchivioChiave.leggi();
    chiamate.clear();
    lento = const Duration(seconds: 2);
    reteGiu = false;
    rifiutaColli = false;
    colliBozza = [];
    Api.staff = false;
  });

  Future<void> monta(WidgetTester tester, Widget schermata, {String lingua = 'it'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(schermata, lingua: lingua));
    await tester.pumpAndSettle();
  }

  /// Il titolo del passo in alto: «2/6 · Destinatario»
  String passo(WidgetTester tester, Testi t, int n, String chiave) => '$n/6 · ${t.t(chiave)}';

  Finder avanti(Testi t) => find.text(t.t('avanti'));

  /// [volte] tocchi su «Avanti» a 80 ms l'uno dall'altro, mentre il server lavora
  Future<void> tocchi(WidgetTester tester, Testi t, int volte) async {
    // il primo tocco spegne il pulsante: gli altri cadono sul suo posto (la clessidra)
    final dove = tester.getCenter(avanti(t));
    for (var i = 0; i < volte; i++) {
      await tester.tapAt(dove);
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  for (final volte in [2, 3]) {
    testWidgets('server lento: $volte tocchi su «Avanti» fanno un passo solo', (tester) async {
      await http.runWithClient(() async {
        final t = Testi('it');
        await monta(tester, const SchermataNuovaSpedizione());
        expect(find.text(passo(tester, t, 1, 'mittente')), findsOneWidget);
        await tocchi(tester, t, volte);
        // mentre lavora: clessidra al posto della scritta, pulsante spento
        expect(find.byType(CircularProgressIndicator), findsWidgets);
        expect(avanti(t), findsNothing);
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
        expect(find.text(passo(tester, t, 2, 'destinatario')), findsOneWidget, reason: 'un passo, non due');
        expect(salvataggi(), 1, reason: 'una bozza salvata, non $volte');
        expect(avanti(t), findsOneWidget, reason: 'pulsante riacceso');
      }, server);
    });
  }

  testWidgets('la rete cade durante il salvataggio: si resta sul passo e il pulsante si riaccende', (tester) async {
    await http.runWithClient(() async {
      final t = Testi('it');
      await monta(tester, const SchermataNuovaSpedizione());
      reteGiu = true;
      await tocchi(tester, t, 2);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.text(passo(tester, t, 1, 'mittente')), findsOneWidget);
      expect(find.text(t.errore('rete')), findsOneWidget);
      expect(avanti(t), findsOneWidget, reason: 'pulsante riacceso dopo l\'errore');
      // la rete torna: un tocco, un passo
      await tocchi(tester, t, 1);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(find.text(passo(tester, t, 2, 'destinatario')), findsOneWidget);
    }, server);
  });

  testWidgets('colli senza misure: «Avanti» si ferma sui colli, misure in rosso, niente salvataggio', (tester) async {
    await http.runWithClient(() async {
      final t = Testi('it');
      lento = const Duration(milliseconds: 300);
      colliBozza = [
        {'tipologia': 2, 'imballaggio': 3, 'peso': 2, 'lunghezza': 0, 'larghezza': 0, 'altezza': 0},
      ];
      await monta(tester, const SchermataNuovaSpedizione(bozzaId: 99));
      for (var i = 0; i < 2; i++) {
        await tocchi(tester, t, 2);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
      expect(find.text(passo(tester, t, 3, 'colli_titolo')), findsOneWidget);
      final prima = salvataggi();
      await tester.ensureVisible(avanti(t));
      await tester.pumpAndSettle();
      await tocchi(tester, t, 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text(passo(tester, t, 3, 'colli_titolo')), findsOneWidget, reason: 'resta sui colli');
      expect(salvataggi(), prima, reason: 'nessun salvataggio coi colli incompleti');
      for (final etichetta in ['lung_cm', 'larg_cm', 'alt_cm']) {
        final campo = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == t.t(etichetta));
        final bordo = tester.widget<TextField>(campo).decoration?.enabledBorder;
        expect(bordo is OutlineInputBorder && bordo.borderSide.color == Stile.rosso, isTrue, reason: etichetta);
      }
      expect(avanti(t), findsOneWidget);
    }, server);
  });

  for (final lingua in ['it', 'en']) {
    testWidgets('percorso normale ($lingua): mittente → destinatario → colli → servizi', (tester) async {
      await http.runWithClient(() async {
        final t = Testi(lingua);
        lento = const Duration(milliseconds: 300);
        colliBozza = [
          {'tipologia': 2, 'imballaggio': 3, 'peso': 2, 'lunghezza': 30, 'larghezza': 20, 'altezza': 10},
        ];
        await monta(tester, const SchermataNuovaSpedizione(bozzaId: 99), lingua: lingua);
        for (final (n, chiave) in [(2, 'destinatario'), (3, 'colli_titolo'), (4, 'servizi_disponibili')]) {
          await tester.ensureVisible(avanti(t));
          await tester.pumpAndSettle();
          await tocchi(tester, t, 1);
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          expect(find.text(passo(tester, t, n, chiave)), findsOneWidget, reason: '$lingua passo $n');
        }
        expect(salvataggi(), 3);
        expect(tester.takeException(), isNull);
      }, server);
    });
  }

  /// Tre tocchi sul pulsante con [testo] mentre il server (3 secondi) lavora, poi si aspetta la fine
  Future<void> treTocchi(WidgetTester tester, String testo, {bool attendi = true}) async {
    await tester.ensureVisible(find.text(testo).last);
    await tester.pumpAndSettle();
    final dove = tester.getCenter(find.text(testo).last);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(dove);
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pump(const Duration(seconds: 15));
    // dopo l'invio l'esito resta aperto sopra la clessidra: niente pumpAndSettle
    attendi ? await tester.pumpAndSettle() : await tester.pump(const Duration(seconds: 1));
  }

  /// Giro completo del cliente con il server a 3 secondi e tre tocchi in ogni passo, fino all'invio
  Future<void> giroCompleto(WidgetTester tester, Testi t) async {
    lento = const Duration(seconds: 3);
    colliBozza = [
      {'tipologia': 2, 'imballaggio': 3, 'peso': 2, 'lunghezza': 30, 'larghezza': 20, 'altezza': 10},
    ];
    await monta(tester, const SchermataNuovaSpedizione(bozzaId: 99), lingua: t.lingua);
    await treTocchi(tester, t.t('avanti'));
    expect(find.text(passo(tester, t, 2, 'destinatario')), findsOneWidget);
    // destinatario nuovo, da salvare in rubrica
    await tester.ensureVisible(find.text(t.t('salva_in_rubrica')));
    await tester.tap(find.text(t.t('salva_in_rubrica')));
    await tester.pumpAndSettle();
    await treTocchi(tester, t.t('avanti'));
    expect(find.text(passo(tester, t, 3, 'colli_titolo')), findsOneWidget, reason: 'i colli si vedono');
    expect(quante('/contatti/aggiungi-da-spedizione'), 1, reason: 'contatto salvato una volta sola');
    await treTocchi(tester, t.t('avanti'));
    expect(find.text(passo(tester, t, 4, 'servizi_disponibili')), findsOneWidget);
    expect(quante('/cliente/api/calcola'), 1);
    await tester.tap(find.text('Express'));
    await tester.pumpAndSettle();
    await treTocchi(tester, t.t('spedisci'));
    expect(find.text(passo(tester, t, 5, 'ritiro')), findsOneWidget);
    await treTocchi(tester, t.t('avanti'));
    expect(find.text(passo(tester, t, 6, 'riepilogo')), findsOneWidget);
    expect(salvataggi(), 5, reason: 'una bozza salvata per passo');
    await treTocchi(tester, t.t('invia_richiesta'), attendi: false);
    expect(quante('/invia_spedizione'), 1, reason: 'una richiesta inviata, non tre');
  }

  for (final lingua in ['it', 'en']) {
    testWidgets('giro completo ($lingua), server a 3 s, tre tocchi in ogni passo: un passo per volta', (tester) async {
      await http.runWithClient(() async {
        final t = Testi(lingua);
        await giroCompleto(tester, t);
        expect(find.text(t.t('spedizione_inviata').replaceAll('{n}', '100')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, server);
    });
  }

  testWidgets('il server rifiuta i colli incompleti: messaggio e pagina dei colli', (tester) async {
    await http.runWithClient(() async {
      final t = Testi('it');
      rifiutaColli = true;
      await giroCompleto(tester, t);
      expect(find.text(passo(tester, t, 3, 'colli_titolo')), findsOneWidget);
      await tester.dragUntilVisible(find.text('Compila i campi obbligatori: Colli 1: Lun (cm)'),
          find.byType(Scrollable).first, const Offset(0, -300));
      expect(find.text('Compila i campi obbligatori: Colli 1: Lun (cm)'), findsOneWidget);
      expect(find.text(t.t('avanti')), findsOneWidget, reason: 'il cliente riprende con «Avanti»');
    }, server);
  });

  testWidgets('staff, bozza riaperta sul riepilogo coi colli senza misure: non parte, apre i colli in rosso', (tester) async {
    await http.runWithClient(() async {
      final t = Testi('it');
      Api.staff = true;
      addTearDown(() => Api.staff = false);
      lento = const Duration(milliseconds: 300);
      colliBozza = [
        {'tipologia': 2, 'imballaggio': 3, 'peso': 2, 'lunghezza': 0, 'larghezza': 0, 'altezza': 0},
      ];
      await monta(tester, const SchermataNuovaSpedizione(bozzaId: 99, riepilogo: true));
      expect(find.text(passo(tester, t, 6, 'riepilogo')), findsOneWidget);
      final invia = find.text(t.t('invia_richiesta')).evaluate().isNotEmpty ? t.t('invia_richiesta') : 'Genera';
      await treTocchi(tester, invia);
      expect(find.text(passo(tester, t, 3, 'colli_titolo')), findsOneWidget);
      expect(quante('/invia_spedizione'), 0, reason: 'coi colli incompleti non si invia');
      final campo = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == t.t('lung_cm'));
      final bordo = tester.widget<TextField>(campo).decoration?.enabledBorder;
      expect(bordo is OutlineInputBorder && bordo.borderSide.color == Stile.rosso, isTrue);
    }, server);
  });

  testWidgets('UnTocco: un secondo tocco mentre il primo lavora non parte; errore → riacceso', (tester) async {
    var giri = 0;
    final chiave = GlobalKey<_ProvaState>();
    await tester.pumpWidget(MaterialApp(home: _Prova(key: chiave)));
    final s = chiave.currentState!;
    final primo = s.unTocco(() async {
      giri++;
      await Future.delayed(const Duration(seconds: 1));
    });
    expect(s.occupato, isTrue);
    await s.unTocco(() async => giri++);
    expect(giri, 1, reason: 'il secondo non parte');
    await tester.pump(const Duration(seconds: 2));
    await primo;
    expect(s.occupato, isFalse);
    // con un errore il pulsante torna acceso lo stesso
    await expectLater(s.unTocco(() async => throw StateError('rotto')), throwsStateError);
    expect(s.occupato, isFalse);
  });
}

class _Prova extends StatefulWidget {
  const _Prova({super.key});

  @override
  State<_Prova> createState() => _ProvaState();
}

class _ProvaState extends State<_Prova> with UnTocco<_Prova> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}
