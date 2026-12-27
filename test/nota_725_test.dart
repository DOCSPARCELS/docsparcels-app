import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:docsparcels_app/schermate/nuova_spedizione.dart';
import 'package:docsparcels_app/schermate/preventivo.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/testi.dart';

/// Nota 725: nel preventivo Nazione, poi Citta', poi CAP e Provincia sulla stessa riga, come nella
/// spedizione; suggerimenti di Google da Citta' e da CAP che compilano gli altri due; provincia anche
/// da mittente predefinito, rubrica, preventivo riaperto e «Inverti». Il preventivo vero, con un
/// server finto. Con FOTO=cartella salva le immagini.
final chiamate = <String>[];

const nazioni = [
  {'codice': 'IT', 'nome': 'Italia', 'cap_obbligatorio': true},
  {'codice': 'DE', 'nome': 'Germania', 'cap_obbligatorio': true},
  {'codice': 'HK', 'nome': 'Hong Kong', 'cap_obbligatorio': false},
];

http.Response ok(Object dati) => http.Response.bytes(utf8.encode(jsonEncode(dati)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

http.Client server() => MockClient((r) async {
      final p = r.url.path;
      final q = r.url.queryParameters;
      chiamate.add('$p ${q['q'] ?? ''}'.trim());
      if (p.endsWith('/api/nazioni/elenco')) return ok({'success': true, 'data': nazioni});
      if (p.endsWith('/api/nazioni/ue')) {
        return ok({'success': true, 'data': {'codici': ['IT', 'DE'], 'territori_da_cap': {}, 'festivi': []}});
      }
      if (p.endsWith('/nuova_spedizione/dati')) {
        return ok({
          'success': true,
          'data': {
            'mittente': {'codice_nazione': 'IT', 'cap': '00184', 'citta': 'Roma', 'provincia': 'RM'},
            'imballaggi': [],
            'motivi_esportazione': [],
          }
        });
      }
      if (p.endsWith('/imballaggi-pubblici')) return ok({'success': true, 'data': {'imballaggi': []}});
      if (p.endsWith('/autocomplete_contatti')) {
        return ok([
          {
            'tipo': 'contatto', 'id': 5, 'codice': 'ROS', 'societa_op': 'Rossi Srl', 'indirizzo_op': 'Via Tornabuoni 1',
            'cap_op': '50123', 'citta_op': 'Firenze', 'provincia_op': 'FI', 'codice_nazione_op': 'IT'
          }
        ]);
      }
      if (p.endsWith('/indirizzi/suggerimenti')) {
        final testo = q['q'] ?? '';
        if (q['nazione'] == 'DE') {
          return ok({'success': true, 'suggerimenti': [{'id': 'de1', 'testo': 'München', 'sotto': 'Bayern, Deutschland'}]});
        }
        return ok({
          'success': true,
          'suggerimenti': RegExp(r'^\d').hasMatch(testo)
              ? [{'id': 'it1', 'testo': '20121', 'sotto': 'Milano MI, Italia'}]
              : [{'id': 'it1', 'testo': 'Milano', 'sotto': 'MI, Italia'}]
        });
      }
      if (p.endsWith('/indirizzi/dettaglio')) {
        return ok({
          'success': true,
          'data': q['id'] == 'de1'
              ? {'citta': 'München', 'cap': '80331', 'provincia': 'BY', 'codice_nazione': 'DE'}
              : {'citta': 'Milano', 'cap': '20121', 'provincia': 'MI', 'codice_nazione': 'IT'}
        });
      }
      if (p.endsWith('/api/nazioni/cap-citta')) {
        // Nota 550: Milano col CAP di Treviglio non va
        final sbagliato = q['citta'] == 'Milano' && q['cap'] == '24058';
        return ok({'success': true, 'data': sbagliato ? {'ok': false, 'messaggio': 'Il CAP 24058 non è di Milano'} : {'ok': true}});
      }
      return ok({'success': true, 'data': {}});
    });

Widget app(Widget home, {String lingua = 'it', bool scuro = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: scuro),
      locale: Locale(lingua),
      supportedLocales: [for (final l in Testi.lingue) Locale(l)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, figlio) => RepaintBoundary(key: const ValueKey('foto'), child: figlio),
      home: home,
    );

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

/// Il campo con quell'etichetta: [i] 0 = Partenza, 1 = Arrivo
Finder campo(String etichetta, int i) =>
    find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == etichetta).at(i);
String testo(WidgetTester tester, String etichetta, int i) => tester.widget<TextField>(campo(etichetta, i)).controller!.text;
int quanti(String etichetta) =>
    find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == etichetta).evaluate().length;

/// Arrivo in Italia gia' scelto (senza nazione Google non suggerisce niente, come prima)
const arrivoIt = SchermataPreventivo(preventivo: {
  'mitt': {'codice_nazione': 'IT', 'cap': '00184', 'citta': 'Roma', 'provincia': 'RM'},
  'dest': {'codice_nazione': 'IT', 'cap': '', 'citta': ''},
});
const arrivoItPubblico = SchermataPreventivo(pubblico: true, preventivo: {
  'mitt': {'codice_nazione': 'IT', 'cap': '00184', 'citta': 'Roma'},
  'dest': {'codice_nazione': 'IT', 'cap': '', 'citta': ''},
});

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

  Future<void> scegliSuggerimento(WidgetTester tester, Finder dove, String scritto, String voce) async {
    await tester.ensureVisible(dove);
    await tester.tap(dove);
    await tester.enterText(dove, scritto);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    if (find.text(voce).evaluate().isEmpty) print('DEBUG chiamate: $chiamate');
    expect(find.text(voce), findsOneWidget, reason: 'suggerimento «$voce» per «$scritto»');
    await tester.tap(find.text(voce));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  testWidgets('ordine: Nazione, Citta\' su una riga, CAP e Provincia sulla stessa riga', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, const SchermataPreventivo());
      for (final i in [0, 1]) {
        final nazione = tester.getRect(find.text('Nazione').at(i));
        final citta = tester.getRect(campo('Città', i));
        final cap = tester.getRect(campo('CAP', i));
        final prov = tester.getRect(campo('Prov.', i));
        expect(nazione.top < citta.top, isTrue, reason: 'Nazione sopra la Città');
        expect(citta.bottom <= cap.top, isTrue, reason: 'Città su una riga, sopra il CAP');
        expect(citta.width > 300, isTrue, reason: 'Città larga tutta la riga: $citta');
        expect((cap.top - prov.top).abs() < 1, isTrue, reason: 'CAP e Provincia sulla stessa riga');
        expect(cap.right < prov.left, isTrue, reason: 'prima il CAP, poi la Provincia');
      }
      await foto(tester, 'preventivo_390_chiaro');
    }, server);
  });

  testWidgets('mittente predefinito: la partenza arriva con la provincia', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, const SchermataPreventivo());
      expect(testo(tester, 'Città', 0), 'Roma');
      expect(testo(tester, 'CAP', 0), '00184');
      expect(testo(tester, 'Prov.', 0), 'RM');
      expect(testo(tester, 'Prov.', 1), '');
    }, server);
  });

  testWidgets('suggerimento scelto dalla Città: CAP e provincia compilati', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, arrivoIt);
      await scegliSuggerimento(tester, campo('Città', 1), 'Mila', 'Milano');
      expect(testo(tester, 'Città', 1), 'Milano');
      expect(testo(tester, 'CAP', 1), '20121');
      expect(testo(tester, 'Prov.', 1), 'MI');
      expect(chiamate.where((c) => c.contains('/indirizzi/suggerimenti')), ['/cliente/api/indirizzi/suggerimenti Mila'],
          reason: 'la città scritta dalla scelta non è una nuova ricerca (nota 715)');
    }, server);
  });

  testWidgets('suggerimento scelto dal CAP: città e provincia compilate', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, arrivoIt);
      await scegliSuggerimento(tester, campo('CAP', 1), '2012', '20121');
      expect(testo(tester, 'Città', 1), 'Milano');
      expect(testo(tester, 'CAP', 1), '20121');
      expect(testo(tester, 'Prov.', 1), 'MI');
    }, server);
  });

  testWidgets('senza accesso: stessi suggerimenti (indirizzo pubblico) e provincia', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, arrivoItPubblico);
      await scegliSuggerimento(tester, campo('Città', 1), 'Mila', 'Milano');
      expect(testo(tester, 'Prov.', 1), 'MI');
      expect(chiamate.any((c) => c.startsWith('/app/api/indirizzi/suggerimenti')), isTrue);
    }, server);
  });

  testWidgets('nota 550: CAP cambiato a mano che non è della città → città e provincia svuotate', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, arrivoIt);
      await scegliSuggerimento(tester, campo('Città', 1), 'Mila', 'Milano');
      await tester.tap(campo('CAP', 1));
      await tester.enterText(campo('CAP', 1), '24058');
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(testo(tester, 'Città', 1), '');
      expect(testo(tester, 'Prov.', 1), '');
      expect(find.text('Il CAP 24058 non è di Milano'), findsOneWidget);
    }, server);
  });

  testWidgets('dalla rubrica: provincia del contatto', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, const SchermataPreventivo());
      await tester.tap(find.byIcon(Icons.people).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Rossi Srl'));
      await tester.pumpAndSettle();
      expect(testo(tester, 'Città', 1), 'Firenze');
      expect(testo(tester, 'Prov.', 1), 'FI');
    }, server);
  });

  testWidgets('dalla scheda del contatto (Spedisci): arrivo con la provincia, partenza da scrivere', (tester) async {
    await http.runWithClient(() async {
      await monta(
          tester,
          const SchermataPreventivo(arrivo: {
            'societa_op': 'Rossi Srl', 'cap_op': '50123', 'citta_op': 'Firenze', 'provincia_op': 'FI', 'codice_nazione_op': 'IT'
          }));
      expect(testo(tester, 'Prov.', 1), 'FI');
      expect(testo(tester, 'Prov.', 0), '');
    }, server);
  });

  testWidgets('Inverti: anche la provincia cambia parte', (tester) async {
    await http.runWithClient(() async {
      await monta(tester, arrivoIt);
      await scegliSuggerimento(tester, campo('Città', 1), 'Mila', 'Milano');
      final inverti = find.text('Inverti partenza e arrivo');
      await tester.ensureVisible(inverti);
      await tester.tap(inverti);
      await tester.pumpAndSettle();
      expect([testo(tester, 'Città', 0), testo(tester, 'Prov.', 0)], ['Milano', 'MI']);
      expect([testo(tester, 'Città', 1), testo(tester, 'Prov.', 1)], ['Roma', 'RM']);
    }, server);
  });

  testWidgets('preventivo riaperto: provincia salvata; nazione senza CAP: niente CAP, la Provincia resta', (tester) async {
    await http.runWithClient(() async {
      await monta(
          tester,
          const SchermataPreventivo(preventivo: {
            'id': 9,
            'mitt': {'codice_nazione': 'IT', 'cap': '20121', 'citta': 'Milano', 'provincia': 'MI'},
            'dest': {'codice_nazione': 'HK', 'cap': '', 'citta': 'Kowloon', 'provincia': ''},
            'colli': [],
          }));
      expect(testo(tester, 'Prov.', 0), 'MI');
      expect(quanti('CAP'), 1, reason: 'Hong Kong non ha il CAP');
      expect(quanti('Prov.'), 2, reason: 'la Provincia resta');
      expect(testo(tester, 'Città', 1), 'Kowloon');
      await foto(tester, 'preventivo_senza_cap');
    }, server);
  });

  testWidgets('preventivo riaperto da un server di prima: provincia presa dal contatto', (tester) async {
    await http.runWithClient(() async {
      await monta(
          tester,
          const SchermataPreventivo(preventivo: {
            'mitt': {
              'codice_nazione': 'DE', 'cap': '80331', 'citta': 'München',
              'contatto': {'societa_op': 'Müller GmbH', 'provincia_op': 'BY', 'codice_nazione_op': 'DE'}
            },
            'dest': null,
          }));
      expect(testo(tester, 'Prov.', 0), 'BY');
    }, server);
  });

  testWidgets('nazione estera con CAP: suggerimento dalla Città con CAP e regione', (tester) async {
    await http.runWithClient(() async {
      await monta(
          tester,
          const SchermataPreventivo(preventivo: {
            'mitt': {'codice_nazione': 'IT', 'cap': '00184', 'citta': 'Roma', 'provincia': 'RM'},
            'dest': {'codice_nazione': 'DE', 'cap': '', 'citta': ''},
          }));
      await scegliSuggerimento(tester, campo('Città', 1), 'Münc', 'München');
      expect([testo(tester, 'Città', 1), testo(tester, 'CAP', 1), testo(tester, 'Prov.', 1)], ['München', '80331', 'BY']);
    }, server);
  });

  testWidgets('Spedisci: la nuova spedizione arriva con la provincia del preventivo', (tester) async {
    await http.runWithClient(() async {
      await monta(
          tester,
          const SchermataNuovaSpedizione(daPreventivo: {
            'mitt': {'codice_nazione': 'IT', 'cap': '20121', 'citta': 'Milano', 'provincia': 'MI', 'contatto': null},
            'dest': {'codice_nazione': 'DE', 'cap': '80331', 'citta': 'München', 'provincia': 'BY', 'contatto': null},
            'documenti': false,
            'colli': [],
          }));
      expect([testo(tester, 'Città', 0), testo(tester, 'CAP', 0), testo(tester, 'Prov.', 0)], ['Milano', '20121', 'MI'],
          reason: 'mittente diverso da quello predefinito (Roma RM): vale il preventivo');
    }, server);
  });

  // Schermi, temi e lingue: niente testi tagliati (un testo che non ci sta e' un errore della prova)
  const misure = {'320': Size(320, 568), '390': Size(390, 844), '430': Size(430, 932), 'ipad': Size(1024, 1366)};
  for (final m in misure.entries) {
    for (final scuro in [false, true]) {
      testWidgets('schermo ${m.key}, tema ${scuro ? 'scuro' : 'chiaro'}, cinque lingue: niente tagliato', (tester) async {
        await http.runWithClient(() async {
          for (final lingua in Testi.lingue) {
            await monta(tester, const SchermataPreventivo(), misura: m.value, lingua: lingua, scuro: scuro);
            expect(tester.takeException(), isNull, reason: '${m.key} $lingua');
            final t = Testi(lingua);
            for (final i in [0, 1]) {
              final prov = tester.getRect(campo(t.t('prov'), i));
              final cap = tester.getRect(campo(t.t('cap'), i));
              expect(prov.right <= m.value.width && cap.width >= 100, isTrue, reason: '${m.key} $lingua: $cap $prov');
            }
            if (lingua == 'it' || lingua == 'de') await foto(tester, 'preventivo_${m.key}_${scuro ? 'scuro' : 'chiaro'}_$lingua');
          }
        }, server);
      });
    }
  }
}
