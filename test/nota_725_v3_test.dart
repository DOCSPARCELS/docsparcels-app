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
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:docsparcels_app/widget/accordo_cap_citta.dart';
import 'package:docsparcels_app/widget/avviso_cap.dart';

/// Nota 725 V2 / V3: scritto nel CAP un numero che Google non conosce (20120, 2012) e toccata la
/// citta' generica («Milano»), nel CAP resta il numero (V2). V3: un CAP che non esiste per quella
/// citta' (20120) e' solo un AVVISO arancione «CAP non trovato per questa città, controllalo», si
/// calcola e si salva lo stesso; un CAP incompleto (2012) e quello di un'altra provincia (90121
/// Roma, nota 468) bloccano come prima. Schermate vere, server finto come quello della V3.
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
        final c = q['citta'], cap = q['cap'];
        if (c == 'Roma' && (cap == '20123' || cap == '90121')) {
          return ok({'success': true, 'data': {'ok': false, 'messaggio': 'Il CAP $cap non corrisponde a Roma: correggilo'}});
        }
        const inesistenti = {'Milano': ['20120'], 'Ancona': ['60100'], 'Roma': ['00100']};
        final avviso = (inesistenti[c] ?? const []).contains(cap) ? avv : '';
        return ok({'success': true, 'data': {'ok': true, 'messaggio': '', 'avviso': avviso}});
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

  testWidgets('preventivo: 20120 e poi «Milano» → 20120 nel CAP, AVVISO arancione, si calcola; corretto in 20123 sparisce',
      (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20120', 'Milano');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1), testo(tester, 'Prov.', 1)], ['20120', 'Milano', 'MI']);
      expect(rosso(tester, 'CAP', 1), isFalse, reason: 'non e\' un errore');
      expect(avvisoAcceso(tester, 1), isTrue);
      expect(find.text(avv), findsOneWidget);
      await foto(tester, 'preventivo_avviso_chiaro');
      await calcola(tester);
      expect(calcolato(), isTrue, reason: 'avviso, non blocco: il preventivo parte');
      await scrivi(tester, campo('CAP', 1), '20123');
      expect(find.text(avv), findsNothing, reason: 'col CAP giusto l\'avviso sparisce');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(avv), findsNothing);
    }, server);
  });

  testWidgets('preventivo: 2012 e poi «Milano» (CAP incompleto) → rosso «CAP incompleto», non si calcola; corretto parte',
      (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '2012', 'Milano');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['2012', 'Milano']);
      expect(rosso(tester, 'CAP', 1), isTrue);
      expect(find.text(inc), findsOneWidget);
      await calcola(tester);
      expect(calcolato(), isFalse, reason: 'il CAP incompleto resta un errore');
      await scrivi(tester, campo('CAP', 1), '20123');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text(inc), findsNothing);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('preventivo: 20120 scritto a mano con Milano gia\' scelta → avviso dal server, si calcola', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('Città', 1), 'Mila', 'Milano, MI, Italia');
      await scrivi(tester, campo('CAP', 1), '20120');
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(testo(tester, 'Città', 1), 'Milano', reason: 'la citta\' non si svuota');
      expect(find.text(avv), findsOneWidget);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('preventivo: 90121 con Roma → bloccato come oggi (nota 468)', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '00185', 'Roma');
      expect(testo(tester, 'Città', 1), 'Roma');
      // poi il CAP di Palermo scritto a mano
      await scrivi(tester, campo('CAP', 1), '90121');
      await calcola(tester);
      expect(calcolato(), isFalse, reason: 'altra provincia: blocco');
      expect(find.text(avv), findsNothing);
    }, server);
  });

  testWidgets('preventivo: 20123 scelto dall\'elenco; 00185 e poi «Roma» → nessun avviso', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20123', '20123');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['20123', 'Milano']);
      expect(avvisoAcceso(tester, 1), isFalse);
      await scegli(tester, campo('CAP', 1), '00185', 'Roma');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['00185', 'Roma']);
      expect(avvisoAcceso(tester, 1), isFalse);
      expect(find.text(avv), findsNothing);
      await calcola(tester);
      expect(calcolato(), isTrue);
    }, server);
  });

  testWidgets('preventivo: dal campo Città il nome completo di Google non resta nella casella', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('Città', 1), 'Mila', 'Milano, MI, Italia');
      expect(testo(tester, 'Città', 1), 'Milano');
      expect(rosso(tester, 'CAP', 1), isFalse);
    }, server);
  });

  testWidgets('preventivo: il dettaglio di Google non risponde → nel CAP resta il numero scritto', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('IT'));
      await scegli(tester, campo('CAP', 1), '20199', 'Milano');
      expect(testo(tester, 'CAP', 1), '20199');
    }, server);
  });

  testWidgets('preventivo: estero con CAP (Germania) → mai il nome nel CAP, solo avviso; 80331 nessun avviso', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('DE'));
      await scegli(tester, campo('CAP', 1), '8099', 'München');
      expect([testo(tester, 'CAP', 1), testo(tester, 'Città', 1)], ['8099', 'München']);
      expect(rosso(tester, 'CAP', 1), isFalse, reason: 'fuori Italia la lunghezza non si controlla');
      await calcola(tester);
      expect(calcolato(), isTrue);
      await scegli(tester, campo('CAP', 1), '80331', '80331');
      expect(avvisoAcceso(tester, 1), isFalse);
      expect(testo(tester, 'CAP', 1), '80331');
    }, server);
  });

  testWidgets('preventivo: nazione senza CAP (Hong Kong) → nessun campo CAP, niente cambia', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, preventivo('HK'));
      expect(find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'CAP').evaluate().length, 1);
    }, server);
  });

  testWidgets('schermo da 320 punti, cinque lingue, tema chiaro e scuro: l\'avviso si legge tutto', (tester) async {
    await http.runWithClient(() async {
      for (final scuro in [false, true]) {
        for (final lingua in Testi.lingue) {
          final t = Testi(lingua);
          await tester.pumpWidget(const SizedBox()); // schermata nuova per ogni lingua
          await monta(tester, preventivo('IT'), misura: const Size(320, 568), lingua: lingua, scuro: scuro);
          await scegli(tester, campo(t.t('cap'), 1), '20120', 'Milano');
          final scritta = find.text(t.t('cap_non_trovato'));
          expect(scritta, findsOneWidget, reason: lingua);
          final r = tester.getRect(scritta);
          expect(r.left >= 0 && r.right <= 320, isTrue, reason: '$lingua: $r');
          expect(tester.renderObject<RenderParagraph>(scritta).didExceedMaxLines, isFalse, reason: lingua);
          expect(tester.takeException(), isNull);
          if (lingua == 'it') {
            await tester.ensureVisible(scritta);
            await tester.pumpAndSettle();
            await foto(tester, 'preventivo_avviso_320_${scuro ? 'scuro' : 'chiaro'}');
          }
        }
      }
    }, server);
  });

  // ---------------------------------------------------------------- regola comune e altre schermate
  testWidgets('regola comune (AccordoCapCitta): 20120 avviso e si va avanti; 2012 blocca finché non cambia', (tester) async {
    await http.runWithClient(() async {
      final cap = TextEditingController(text: 'Milano'), citta = TextEditingController();
      final segnati = <String>[];
      final a = AccordoCapCitta(cap: cap, citta: citta, nazione: () => 'IT', sbagliati: (m, c) => segnati.add('$c: $m'));
      a.scelta({'citta': 'Milano', 'cap': '', 'scritto': '20120', 'scritto_fra_i_suggerimenti': false, 'messaggio_cap': inc},
          daCitta: false);
      expect(cap.text, '20120');
      expect(a.avviso.value, isTrue);
      expect(segnati, isEmpty);
      expect(await a.controlla(), isTrue, reason: 'avviso: si salva e si genera lo stesso');
      expect(a.avviso.value, isTrue, reason: 'il server conferma l\'avviso');
      cap.text = 'Milano';
      a.scelta({'citta': 'Milano', 'cap': '', 'scritto': '2012', 'scritto_fra_i_suggerimenti': false, 'messaggio_cap': inc},
          daCitta: false);
      expect(segnati, ['cap: $inc']);
      expect(await a.controlla(), isFalse);
      cap.text = '20123';
      a.capScritto();
      expect(a.avviso.value, isFalse);
      expect(await a.controlla(), isTrue);
      expect(a.avviso.value, isFalse);
      a.dispose();
    }, server);
  });

  Future<void> provaSchermata(WidgetTester tester, Widget schermata) async {
    await monta(tester, schermata);
    await scegli(tester, campo('CAP'), '20120', 'Milano');
    expect(testo(tester, 'CAP'), '20120', reason: 'nel CAP il numero scritto');
    expect(testo(tester, 'Città'), 'Milano');
    expect(rosso(tester, 'CAP'), isFalse, reason: 'avviso, non errore');
    expect(avvisoAcceso(tester), isTrue);
    expect(find.text(avv), findsOneWidget);
  }

  testWidgets('nuova spedizione (mittente): 20120 + Milano → avviso', (tester) async {
    await http.runWithClient(() => provaSchermata(tester, const SchermataNuovaSpedizione()), server);
  });

  testWidgets('ritiro: 20120 + Milano → avviso', (tester) async {
    await http.runWithClient(() => provaSchermata(tester, const SchermataPrenotaRitiro()), server);
  });

  testWidgets('registrazione: 20120 + Milano → avviso', (tester) async {
    await http.runWithClient(() => provaSchermata(tester, const SchermataCompletaRegistrazione()), server);
  });

  testWidgets('rubrica (contatto nuovo): 20120 + Milano → avviso sotto la casella', (tester) async {
    await http.runWithClient(
        () => provaSchermata(tester, const SchermataContatto(iniziale: {'codice_nazione_op': 'IT'}, propria: false)), server);
  });

  testWidgets('spedizione senza accesso: 20120 + Milano → avviso; 2012 → rosso e invio bloccato', (tester) async {
    await http.runWithClient(() async {
      const ospite = SchermataSpedizioneOspite(
        calcolo: {'mitt_codice_nazione': 'IT', 'dest_codice_nazione': 'IT', 'mitt_cap': '', 'dest_cap': '', 'colli': []},
        tariffa: {'id': 1, 'nome': 'Standard', 'totale': 10},
        nazioneMitt: 'Italia',
        nazioneDest: 'Italia',
      );
      await provaSchermata(tester, ospite);
      await scegli(tester, campo('CAP'), '2012', 'Milano');
      expect(testo(tester, 'CAP'), '2012');
      expect(rosso(tester, 'CAP'), isTrue);
      expect(find.text(inc), findsOneWidget);
      expect(avvisoAcceso(tester), isFalse);
    }, server);
  });
}
