import 'dart:convert';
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
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/accordo_cap_citta.dart';

/// Nota 725 V2: scritto nel CAP un numero che Google non conosce (20120, 2012) e toccata la citta'
/// generica («Milano»), nel CAP restava il nome della citta'. Ora resta il numero, il CAP e' rosso
/// con «CAP incompleto o non trovato, controllalo» e niente calcolo o salvataggio finche' non si
/// corregge. Schermate vere, server finto.
final chiamate = <String>[];
const msg = 'CAP incompleto o non trovato, controllalo';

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
        // come il server di oggi: 20120 e 2012 per Milano li da' buoni; un CAP di un'altra citta' no
        final sbagliato = q['citta'] == 'Roma' && q['cap'] == '20123';
        return ok({'success': true, 'data': sbagliato ? {'ok': false, 'messaggio': 'Il CAP 20123 non corrisponde a Roma: correggilo'} : {'ok': true}});
      }
      if (p.endsWith('/cliente/api/calcola') || p.endsWith('/preventivo-pubblico')) {
        return ok({'success': true, 'data': [], 'servizi': []});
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

  Future<void> monta(WidgetTester tester, Widget schermata, {Size misura = const Size(390, 844), String lingua = 'it'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = misura;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(schermata, lingua: lingua));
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

  for (final scritto in ['20120', '2012']) {
    testWidgets('preventivo: $scritto e poi «Milano» → Milano in Città, $scritto nel CAP, rosso, niente calcolo; '
        'corretto in 20123 parte', (tester) async {
      await http.runWithClient(() async {
        await monta(tester, preventivo('IT'));
        await scegli(tester, campo('CAP', 1), scritto, 'Milano');
        expect(testo(tester, 'CAP', 1), scritto, reason: 'nel CAP il numero scritto, non «Milano»');
        expect(testo(tester, 'Città', 1), 'Milano');
        expect(testo(tester, 'Prov.', 1), 'MI');
        expect(rosso(tester, 'CAP', 1), isTrue, reason: 'CAP rosso');
        expect(find.text(msg), findsOneWidget);
        await calcola(tester);
        expect(calcolato(), isFalse, reason: 'il preventivo non parte');
        expect(find.text(msg), findsOneWidget);
        // corretto a mano: rosso e messaggio spariscono, poi il Calcola parte
        await scrivi(tester, campo('CAP', 1), '20123');
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(rosso(tester, 'CAP', 1), isFalse);
        expect(find.text(msg), findsNothing);
        await calcola(tester);
        expect(calcolato(), isTrue, reason: 'col CAP giusto il preventivo parte');
      }, server);
    });
  }

  testWidgets('preventivo: 20123 scelto dall\'elenco → nessun errore', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20123', '20123');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1), testo(tester, 'Prov.', 1)], ['20123', 'Milano', 'MI']);
      expect(rosso(tester, 'CAP', 1), isFalse);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('preventivo: 00185 e poi «Roma» (città senza CAP) → CAP valido, nessun errore', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '00185', 'Roma');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['00185', 'Roma']);
      expect(rosso(tester, 'CAP', 1), isFalse);
      expect(find.text(msg), findsNothing);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('preventivo: dal campo Città il nome completo di Google non resta nella casella', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('Città', 1), 'Mila', 'Milano, MI, Italia');
      expect(testo(tester, 'Città', 1), 'Milano');
      expect(testo(tester, 'Prov.', 1), 'MI');
      expect(rosso(tester, 'CAP', 1), isFalse, reason: 'dalla Città il CAP si comporta come prima (nota 550)');
    }, server);
  });

  testWidgets('preventivo: il dettaglio di Google non risponde → nel CAP resta il numero scritto', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20199', 'Milano');
      expect(testo(tester, 'CAP', 1), '20199');
    }, server);
  });

  testWidgets('preventivo: nazione estera con CAP (Germania) → stesso controllo', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('DE'));
      await scegli(tester, campo('CAP', 1), '8099', 'München');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['8099', 'München']);
      expect(rosso(tester, 'CAP', 1), isTrue);
      await scegli(tester, campo('CAP', 1), '80331', '80331');
      expect(rosso(tester, 'CAP', 1), isFalse);
      expect(testo(tester, 'CAP', 1), '80331');
    }, server);
  });

  testWidgets('preventivo: nazione senza CAP (Hong Kong) → nessun campo CAP, niente cambia', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('HK'));
      expect(find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'CAP').evaluate().length, 1);
    }, server);
  });

  testWidgets('schermo da 320 punti, cinque lingue: il messaggio si legge tutto', (tester) async {
    await http.runWithClient(() async {
      for (final lingua in Testi.lingue) {
        final t = Testi(lingua);
        await tester.pumpWidget(const SizedBox()); // schermata nuova per ogni lingua
        await monta(tester, preventivo('IT'), misura: const Size(320, 568), lingua: lingua);
        await scegli(tester, campo(t.t('cap'), 1), '20120', 'Milano');
        final scritta = find.text(t.t('cap_non_trovato'));
        expect(scritta, findsOneWidget, reason: lingua);
        final r = tester.getRect(scritta);
        expect(r.left >= 0 && r.right <= 320, isTrue, reason: '$lingua: $r');
        final par = tester.renderObject<RenderParagraph>(scritta);
        expect(par.didExceedMaxLines, isFalse, reason: '$lingua: niente tagliato');
        expect(tester.takeException(), isNull);
      }
    }, server);
  });

  // ---------------------------------------------------------------- le altre schermate (punto 6)
  testWidgets('regola comune (AccordoCapCitta): blocca finché resta quel CAP, cambiato riparte', (tester) async {
    await http.runWithClient(() async {
      final cap = TextEditingController(text: 'Milano'), citta = TextEditingController();
      final segnati = <String>[];
      final a = AccordoCapCitta(cap: cap, citta: citta, nazione: () => 'IT', sbagliati: (m, c) => segnati.add('$c: $m'));
      a.scelta({'citta': 'Milano', 'cap': '', 'scritto': '20120', 'scritto_fra_i_suggerimenti': false, 'messaggio_cap': msg},
          daCitta: false);
      expect(cap.text, '20120');
      expect(segnati, ['cap: $msg']);
      expect(await a.controlla(), isFalse, reason: 'salvataggio o invio bloccato');
      cap.text = '20123';
      a.capScritto();
      expect(await a.controlla(), isTrue, reason: 'corretto: si va avanti');
      a.dispose();
    }, server);
  });

  Future<void> provaSchermata(WidgetTester tester, Widget schermata, String etichettaCap, String etichettaCitta,
      {int i = 0}) async {
    await monta(tester, schermata);
    await scegli(tester, campo(etichettaCap, i), '20120', 'Milano');
    expect(testo(tester, etichettaCap, i), '20120', reason: 'nel CAP il numero scritto');
    expect(testo(tester, etichettaCitta, i), 'Milano');
  }

  testWidgets('nuova spedizione (mittente): 20120 + Milano → numero nel CAP, rosso, messaggio', (tester) async {
    await http.runWithClient(() async {
      await provaSchermata(tester, const SchermataNuovaSpedizione(), 'CAP', 'Città');
      expect(rosso(tester, 'CAP'), isTrue);
      expect(find.text(msg), findsOneWidget);
    }, server);
  });

  testWidgets('ritiro: 20120 + Milano → numero nel CAP, rosso, messaggio', (tester) async {
    await http.runWithClient(() async {
      await provaSchermata(tester, const SchermataPrenotaRitiro(), 'CAP', 'Città');
      expect(rosso(tester, 'CAP'), isTrue);
      // il ritiro mostra i suoi errori in fondo alla pagina, sopra il pulsante
      await tester.scrollUntilVisible(find.text(msg), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(msg), findsOneWidget);
    }, server);
  });

  testWidgets('registrazione: 20120 + Milano → numero nel CAP, rosso, messaggio', (tester) async {
    await http.runWithClient(() async {
      await provaSchermata(tester, const SchermataCompletaRegistrazione(), 'CAP', 'Città');
      expect(rosso(tester, 'CAP'), isTrue);
      expect(find.text(msg), findsOneWidget);
    }, server);
  });

  testWidgets('rubrica (contatto nuovo): 20120 + Milano → numero nel CAP e avviso', (tester) async {
    await http.runWithClient(() async {
      await provaSchermata(
          tester, const SchermataContatto(iniziale: {'codice_nazione_op': 'IT'}, propria: false), 'CAP', 'Città');
      expect(find.text(msg), findsOneWidget, reason: 'la rubrica avvisa col suo messaggio in basso');
    }, server);
  });

  testWidgets('spedizione senza accesso: 20120 + Milano → numero nel CAP, rosso, messaggio, invio bloccato', (tester) async {
    await http.runWithClient(() async {
      await provaSchermata(
          tester,
          const SchermataSpedizioneOspite(
            calcolo: {'mitt_codice_nazione': 'IT', 'dest_codice_nazione': 'IT', 'mitt_cap': '', 'dest_cap': '', 'colli': []},
            tariffa: {'id': 1, 'nome': 'Standard', 'totale': 10},
            nazioneMitt: 'Italia',
            nazioneDest: 'Italia',
          ),
          'CAP',
          'Città');
      expect(rosso(tester, 'CAP'), isTrue);
      expect(find.text(msg), findsOneWidget);
    }, server);
  });
}
