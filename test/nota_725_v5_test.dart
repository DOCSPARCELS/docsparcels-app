import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:docsparcels_app/schermate/completa_registrazione.dart';
import 'package:docsparcels_app/schermate/mio_profilo.dart';
import 'package:docsparcels_app/schermate/nuova_spedizione.dart';
import 'package:docsparcels_app/schermate/prenota_ritiro.dart';
import 'package:docsparcels_app/schermate/preventivo.dart';
import 'package:docsparcels_app/schermate/spedizione_ospite.dart';
import 'package:docsparcels_app/servizi/api.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/accordo_cap_citta.dart';
import 'package:docsparcels_app/widget/avviso_cap.dart';

/// Nota 725 V5: il CAP che non esiste per quella citta' (20120 Milano, 00100 Roma, 60100 Ancona)
/// BLOCCA come quello di un'altra provincia (nota 468), col testo «CAP non trovato per questa
/// città, controllalo» nella lingua dell'app. Schermate vere, server finto come quello nuovo:
/// ok false e tipo 'non_trovato'. Il test della V3 resta: e' l'app nuova col server di prima.
final chiamate = <String>[];
const avv = 'CAP non trovato per questa città, controllalo';
const inc = 'CAP incompleto, controllalo';

const nazioni = [
  {'codice': 'IT', 'nome': 'Italia', 'cap_obbligatorio': true},
  {'codice': 'DE', 'nome': 'Germania', 'cap_obbligatorio': true},
  {'codice': 'HK', 'nome': 'Hong Kong', 'cap_obbligatorio': false},
];

http.Response ok(Object dati) => http.Response.bytes(utf8.encode(jsonEncode(dati)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

/// Suggerimenti come Google: un CAP vero e' fra le voci, uno che non esiste da' solo la citta' generica
List<Map<String, String>> suggerimenti(String q, String nazione) {
  if (nazione == 'DE') {
    return q.startsWith('8033') && q.length == 5
        ? [{'id': 'de80331', 'testo': '80331', 'sotto': 'München, Deutschland'}]
        : [{'id': 'de_gen', 'testo': 'München', 'sotto': 'Bayern, Deutschland'}];
  }
  if (q == '20123') return [{'id': 'it20123', 'testo': '20123', 'sotto': 'Milano MI, Italia'}];
  if (q == '00185') {
    return [
      {'id': 'it00185', 'testo': '00185', 'sotto': 'Roma RM, Italia'},
      {'id': 'roma_gen', 'testo': 'Roma', 'sotto': 'RM, Italia'},
    ];
  }
  if (q == '20199') return [{'id': 'rotto', 'testo': 'Milano', 'sotto': 'MI, Italia'}];
  if (RegExp(r'^\d').hasMatch(q)) return [{'id': 'milano_gen', 'testo': 'Milano', 'sotto': 'MI, Italia'}];
  return [{'id': 'milano_gen', 'testo': 'Milano, MI, Italia', 'sotto': ''}];
}

Map<String, String>? dettaglio(String id) => {
      'it20123': {'citta': 'Milano', 'cap': '20123', 'provincia': 'MI'},
      'it00185': {'citta': 'Roma', 'cap': '00185', 'provincia': 'RM'},
      'milano_gen': {'citta': 'Milano', 'cap': '', 'provincia': 'MI'},
      'roma_gen': {'citta': 'Roma', 'cap': '', 'provincia': 'RM'},
      'de80331': {'citta': 'München', 'cap': '80331', 'provincia': 'BY'},
      'de_gen': {'citta': 'München', 'cap': '', 'provincia': 'BY'},
    }[id];

http.Client server() => MockClient((r) async {
      final p = r.url.path;
      final q = r.url.queryParameters;
      chiamate.add('${r.method} $p');
      if (p.endsWith('/api/nazioni/elenco')) return ok({'success': true, 'data': nazioni});
      if (p.endsWith('/api/nazioni/ue')) {
        return ok({'success': true, 'data': {'codici': ['IT', 'DE'], 'territori_da_cap': {}, 'festivi': []}});
      }
      if (p.endsWith('/nuova_spedizione/dati')) {
        return ok({
          'success': true,
          'data': {
            'mittente': {'codice_nazione': 'IT', 'cap': '00184', 'citta': 'Roma', 'provincia': 'RM'},
            'imballaggi': [], 'motivi_esportazione': [], 'tipologie': [],
          }
        });
      }
      if (p.endsWith('/indirizzi/suggerimenti')) {
        return ok({'success': true, 'suggerimenti': suggerimenti(q['q'] ?? '', q['nazione'] ?? '')});
      }
      if (p.endsWith('/indirizzi/dettaglio')) {
        final d = dettaglio(q['id'] ?? '');
        // «rotto»: il dettaglio di Google non risponde
        if (d == null) return http.Response('errore', 500);
        return ok({'success': true, 'data': {...d, 'codice_nazione': q['id']!.startsWith('de') ? 'DE' : 'IT'}});
      }
      if (p.endsWith('/api/nazioni/cap-citta')) {
        // come il server della V3: un'altra provincia blocca (nota 468); un CAP che non esiste per
        // una citta' con piu' CAP e' un avviso (ok resta true)
        // come il server della V5: l'altra provincia e il CAP che non esiste bloccano (ok false)
        final c = q['citta'], cap = q['cap'];
        if (c == 'Roma' && (cap == '20123' || cap == '90121')) {
          return ok({'success': true, 'data': {'ok': false, 'tipo': 'provincia', 'avviso': '',
            'messaggio': 'Il CAP $cap non corrisponde a Roma: correggilo'}});
        }
        const inesistenti = {'Milano': ['20120'], 'Ancona': ['60100'], 'Roma': ['00100']};
        if ((inesistenti[c] ?? const []).contains(cap)) {
          return ok({'success': true, 'data': {'ok': false, 'tipo': 'non_trovato', 'messaggio': avv, 'avviso': avv}});
        }
        return ok({'success': true, 'data': {'ok': true, 'tipo': '', 'messaggio': '', 'avviso': ''}});
      }
      if (p.endsWith('/cliente/api/calcola') || p.endsWith('/preventivo-pubblico')) {
        return ok({'success': true, 'data': [], 'servizi': []});
      }
      return ok({'success': true, 'data': {}});
    });

Widget app(Widget home, {String lingua = 'it', bool scuro = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: scuro),
      builder: (context, figlio) => RepaintBoundary(key: const ValueKey('foto'), child: figlio),
      locale: Locale(lingua),
      supportedLocales: [for (final l in Testi.lingue) Locale(l)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );

Finder campo(String etichetta, [int i = 0]) =>
    find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == etichetta).at(i);
String testo(WidgetTester tester, String etichetta, [int i = 0]) =>
    tester.widget<TextField>(campo(etichetta, i)).controller!.text;

/// Il bordo rosso del campo (bordi rossi delle schermate: Stile.rosso)
bool rosso(WidgetTester tester, String etichetta, [int i = 0]) {
  final d = tester.widget<TextField>(campo(etichetta, i)).decoration;
  final b = d?.enabledBorder;
  // alcune schermate segnano il campo col bordo rosso, altre con errorText (bordo d'errore del tema)
  return (b is OutlineInputBorder && b.borderSide.color == Stile.rosso) || d?.errorText != null;
}

/// L'avviso della casella CAP numero [i] (AvvisoCap) e' acceso?
bool avvisoAcceso(WidgetTester tester, [int i = 0]) => tester.widget<AvvisoCap>(find.byType(AvvisoCap).at(i)).avviso.value;

/// Immagini per la risposta (FOTO=cartella)
Future<void> foto(WidgetTester tester, String nome) async {
  final cartella = Platform.environment['FOTO'];
  if (cartella == null) return;
  debugDisableShadows = false;
  for (final r in tester.allRenderObjects) {
    r.markNeedsPaint();
  }
  await tester.pump();
  await tester.runAsync(() async {
    final r = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('foto')));
    final png = await (await r.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
    File('$cartella/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
  debugDisableShadows = true;
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final montserrat = FontLoader('Montserrat');
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      montserrat.addFont(rootBundle.load('assets/font/Montserrat-$p.ttf'));
    }
    await montserrat.load();
    final radice = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    final icone = File('$radice/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icone.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icone.readAsBytesSync())))).load();
    }
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({'chiave_app': 'prova'});
    await ArchivioChiave.leggi();
    chiamate.clear();
  });

  Future<void> monta(WidgetTester tester, Widget schermata,
      {Size misura = const Size(390, 844), String lingua = 'it', bool scuro = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = misura;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(schermata, lingua: lingua, scuro: scuro));
    await tester.pumpAndSettle();
  }

  Future<void> scrivi(WidgetTester tester, Finder dove, String scritto) async {
    await tester.ensureVisible(dove);
    await tester.pumpAndSettle();
    await tester.tap(dove);
    await tester.enterText(dove, scritto);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  Future<void> scegli(WidgetTester tester, Finder dove, String scritto, String voce) async {
    await scrivi(tester, dove, scritto);
    expect(find.text(voce), findsWidgets, reason: 'suggerimento «$voce» per «$scritto»');
    await tester.tap(find.text(voce).last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  // Preventivo del cliente, arrivo in Italia (o Germania), colli gia' scritti: il Calcola partirebbe
  SchermataPreventivo preventivo(String nazioneArrivo) => SchermataPreventivo(preventivo: {
        'mitt': {'codice_nazione': 'IT', 'cap': '00184', 'citta': 'Roma', 'provincia': 'RM'},
        'dest': {'codice_nazione': nazioneArrivo, 'cap': '', 'citta': ''},
        'colli': [{'peso': 1, 'tipologia': 2}],
        'residenziale': 0,
      });

  Future<void> calcola(WidgetTester tester) async {
    final pulsante = find.text('Calcola');
    await tester.ensureVisible(pulsante);
    await tester.pumpAndSettle();
    await tester.tap(pulsante);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  bool calcolato() => chiamate.any((c) => c.endsWith('/cliente/api/calcola'));


  testWidgets('preventivo: 20120 e poi «Milano» → rosso «CAP non trovato», non si calcola; 20123 parte', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20120', 'Milano');
      expect(testo(tester, 'CAP', 1), '20120', reason: 'il numero scritto resta');
      expect(rosso(tester, 'CAP', 1), isTrue);
      expect(find.text(avv), findsWidgets);
      expect(avvisoAcceso(tester, 1), isFalse, reason: 'non piu\' solo avviso');
      await calcola(tester);
      expect(calcolato(), isFalse, reason: 'blocco');
      await foto(tester, 'preventivo_blocco_chiaro');
      await scrivi(tester, campo('CAP', 1), '20123');
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await calcola(tester);
      expect(calcolato(), isTrue, reason: 'col CAP giusto si calcola');
    }, server);
  });

  testWidgets('preventivo: 20120 scritto a mano con Milano già scelta → come l\'altra provincia: città svuotata, testo, niente calcolo',
      (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('Città', 1), 'Mila', 'Milano, MI, Italia');
      await scrivi(tester, campo('CAP', 1), '20120');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(testo(tester, 'CAP', 1), '20120');
      expect(testo(tester, 'Città', 1), '', reason: 'come nota 468: si svuota il campo non cambiato per ultimo');
      expect(find.text(avv), findsWidgets);
      await calcola(tester);
      expect(calcolato(), isFalse);
    }, server);
  });

  testWidgets('00100 Roma e 60100 Ancona → bloccati (regola comune), 00185 Roma passa', (tester) async {
    await http.runWithClient(() async {
      for (final (cap, citta, atteso) in [('00100', 'Roma', false), ('60100', 'Ancona', false), ('00185', 'Roma', true)]) {
        final segnati = <String>[];
        final a = AccordoCapCitta(cap: TextEditingController(text: cap), citta: TextEditingController(text: citta),
            nazione: () => 'IT', testoNonTrovato: () => avv, sbagliati: (m, c) => segnati.add(m));
        expect(await a.controlla(), atteso, reason: '$cap $citta');
        expect(segnati, atteso ? isEmpty : [avv]);
        a.dispose();
      }
    }, server);
  });

  testWidgets('preventivo: 90121 con Roma → bloccato come oggi, testo dell\'altra provincia', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '00185', 'Roma');
      await scrivi(tester, campo('CAP', 1), '90121');
      await calcola(tester);
      expect(calcolato(), isFalse);
      expect(find.text(avv), findsNothing);
    }, server);
  });

  testWidgets('preventivo: 20123 e 00185 dall\'elenco → passano; Germania come oggi', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20123', '20123');
      await scegli(tester, campo('CAP', 1), '00185', 'Roma');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['00185', 'Roma']);
      expect(rosso(tester, 'CAP', 1), isFalse);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('preventivo: estero (Germania) → nessun blocco', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('DE'));
      await scegli(tester, campo('CAP', 1), '8099', 'München');
      expect(rosso(tester, 'CAP', 1), isFalse);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('cinque lingue: il blocco ha il testo nella lingua dell\'app', (tester) async {
    await http.runWithClient(() async {
      for (final lingua in Testi.lingue) {
        final t = Testi(lingua);
        await tester.pumpWidget(const SizedBox());
        await monta(tester, preventivo('IT'), misura: const Size(320, 568), lingua: lingua);
        await scegli(tester, campo(t.t('cap'), 1), '20120', 'Milano');
        expect(find.text(t.t('cap_non_trovato')), findsWidgets, reason: lingua);
        if (lingua != 'it') expect(find.text(avv), findsNothing, reason: '$lingua: niente testo italiano');
        expect(tester.takeException(), isNull);
      }
    }, server);
  });

  testWidgets('regola comune (AccordoCapCitta): 20120 blocca col testo dato, 20123 passa', (tester) async {
    await http.runWithClient(() async {
      final cap = TextEditingController(text: 'Milano'), citta = TextEditingController();
      final segnati = <String>[];
      final a = AccordoCapCitta(cap: cap, citta: citta, nazione: () => 'IT', testoNonTrovato: () => 'TRADOTTO',
          sbagliati: (m, c) => segnati.add('$c: $m'));
      a.scelta({'citta': 'Milano', 'cap': '', 'scritto': '20120', 'scritto_fra_i_suggerimenti': false, 'messaggio_cap': inc},
          daCitta: false);
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      expect(segnati, ['cap: TRADOTTO']);
      expect(a.avviso.value, isFalse);
      expect(await a.controlla(), isFalse, reason: 'non si salva e non si genera');
      cap.text = '20123';
      a.capScritto();
      expect(await a.controlla(), isTrue);
      // senza testo tradotto vale quello del server
      final b = AccordoCapCitta(cap: TextEditingController(text: '20120'), citta: TextEditingController(text: 'Milano'),
          nazione: () => 'IT', sbagliati: (m, c) => segnati.add('b $c: $m'));
      expect(await b.controlla(), isFalse);
      expect(segnati.last, 'b cap: $avv');
      a.dispose();
      b.dispose();
    }, server);
  });

  // conRosso false: la rubrica segnala il blocco col messaggio in basso (come per la nota 468)
  Future<void> provaSchermata(WidgetTester tester, Widget schermata, {bool conRosso = true}) async {
    await monta(tester, schermata);
    await scegli(tester, campo('CAP'), '20120', 'Milano');
    expect(testo(tester, 'CAP'), '20120', reason: 'nel CAP il numero scritto');
    if (conRosso) expect(rosso(tester, 'CAP'), isTrue, reason: 'blocco');
    expect(avvisoAcceso(tester), isFalse);
    if (find.text(avv).evaluate().isEmpty) {
      // il messaggio sta in fondo alla schermata, sopra il pulsante
      await tester.dragUntilVisible(find.text(avv), find.byType(Scrollable).first, const Offset(0, -300));
    }
    expect(find.text(avv), findsWidgets);
  }

  testWidgets('nuova spedizione (mittente): 20120 + Milano → blocco', (tester) async {
    await http.runWithClient(() => provaSchermata(tester, const SchermataNuovaSpedizione()), server);
  });

  testWidgets('ritiro: 20120 + Milano → blocco', (tester) async {
    await http.runWithClient(() => provaSchermata(tester, const SchermataPrenotaRitiro()), server);
  });

  testWidgets('registrazione: 20120 + Milano → blocco', (tester) async {
    await http.runWithClient(() => provaSchermata(tester, const SchermataCompletaRegistrazione()), server);
  });

  testWidgets('rubrica (contatto nuovo): 20120 + Milano → blocco', (tester) async {
    await http.runWithClient(
        () => provaSchermata(tester, const SchermataContatto(iniziale: {'codice_nazione_op': 'IT'}, propria: false),
            conRosso: false), server);
  });

  // Spedizione senza accesso e passo del mittente/destinatario di Nuova spedizione controllano al
  // momento dell'invio con Api.capCittaEsito: il testo dipende da nonTrovato
  test('Api.capCittaEsito: 20120 Milano blocca come non trovato, 90121 Roma come altra provincia, 20123 passa', () async {
    await http.runWithClient(() async {
      final a = await Api.capCittaEsito('Milano', '20120', 'IT', pubblico: true);
      expect([a.errore, a.nonTrovato, a.avviso], [avv, true, false]);
      final b = await Api.capCittaEsito('Roma', '90121', 'IT');
      expect([b.errore != null, b.nonTrovato], [true, false]);
      final c = await Api.capCittaEsito('Milano', '20123', 'IT');
      expect([c.errore, c.nonTrovato], [null, false]);
    }, server);
  });

  test('app nuova col server di prima (ok true + avviso): resta l\'avviso, niente blocco', () async {
    await http.runWithClient(() async {
      final e = await Api.capCittaEsito('Milano', '20120', 'IT');
      expect([e.errore, e.avviso, e.nonTrovato], [null, true, false]);
    }, () => MockClient((r) async => ok({'success': true, 'data': {'ok': true, 'messaggio': '', 'avviso': avv}})));
  });

  test('server che non risponde: niente blocco (controlla il calcolo sul server)', () async {
    await http.runWithClient(() async {
      final e = await Api.capCittaEsito('Milano', '20120', 'IT');
      expect([e.errore, e.nonTrovato], [null, false]);
    }, () => MockClient((r) async => http.Response('errore', 500)));
  });
}
