import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:docsparcels_app/admin/blocco_staff.dart';
import 'package:docsparcels_app/schermate/profilo.dart';
import 'package:docsparcels_app/servizi/api.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/widget/calendario_ritiro.dart';
import 'package:docsparcels_app/widget/cornice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Nota 648 V3 (ritiro al massimo entro 4 giorni lavorativi) e nota 650 (home dell'app).
/// Con FOTO=cartella salva anche le immagini della home.
http.Response _json(Object corpo) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

Widget casa(Widget figlio, {bool scuro = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: scuro),
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: RepaintBoundary(key: const ValueKey('foto'), child: figlio),
    );

Future<void> foto(WidgetTester tester, String nome) async {
  final cartella = Platform.environment['FOTO'];
  if (cartella == null) return;
  await tester.runAsync(() async {
    final r = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('foto')));
    final png = await (await r.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
    File('$cartella/$nome.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final montserrat = FontLoader('Montserrat');
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      montserrat.addFont(rootBundle.load('assets/font/Montserrat-$p.ttf'));
    }
    await montserrat.load();
    const simboli = 'packages/material_symbols_icons/MaterialSymbolsOutlined';
    await (FontLoader(simboli)
          ..addFont(rootBundle.load('packages/material_symbols_icons/lib/fonts/MaterialSymbolsOutlined.ttf')))
        .load();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
  });

  test('648 V3: ultimo giorno, il quarto lavorativo dopo oggi', () {
    final festivi = {'2026-12-25', '2026-12-26', '2027-01-01'};
    expect(CalendarioRitiro.ultimoGiorno(festivi, oggi: DateTime(2026, 12, 19)), '2026-12-24');
    expect(CalendarioRitiro.ultimoGiorno(festivi, oggi: DateTime(2026, 12, 23, 23, 30)), '2026-12-30');
    expect(CalendarioRitiro.ultimoGiorno({}, oggi: DateTime(2026, 10, 23)), '2026-10-29'); // cambio dell'ora
  });

  testWidgets('648 V3: il calendario si ferma al limite e lo scrive', (tester) async {
    String? scelto;
    Future<void> apri(String attuale) async {
      await tester.pumpWidget(casa(Scaffold(
          body: Builder(
              builder: (c) => TextButton(
                  onPressed: () async => scelto = await CalendarioRitiro.scegli(c,
                      primo: '2026-12-21', ultimo: '2026-12-24', festivi: {'2026-12-25'}, attuale: attuale),
                  child: const Text('apri'))))));
      await tester.tap(find.text('apri'));
      await tester.pumpAndSettle();
    }

    await apri('2027-03-10'); // data vecchia oltre il limite: si apre lo stesso, dal primo giorno
    expect(find.text('Il ritiro si può prenotare al massimo entro 4 giorni lavorativi'), findsOneWidget);
    await foto(tester, 'app_calendario');
    await tester.tap(find.text('28')); // lunedi' oltre il limite: grigio
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(scelto, '2026-12-21');
    await apri('2026-12-22');
    await tester.tap(find.text('24'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(scelto, '2026-12-24');
  });

  Future<void> home(WidgetTester tester, {required bool staff, bool credito = false, bool scuro = false, double larghezza = 390}) async {
    tester.view.physicalSize = Size(larghezza * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(() {
      Api.staff = false;
      BloccoStaff.disattiva();
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(casa(SchermataProfilo(staff: staff), scuro: scuro));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
    }, () => MockClient((r) async {
          final p = r.url.path;
          if (p.endsWith('/app/api/io')) return _json({'success': true, 'data': {'nome_completo': 'Luca Prova', 'codice': 'C0001', 'ruolo': 'cliente'}});
          if (p.endsWith('/admin/permessi')) {
            return _json({'success': true, 'data': {'nome_completo': 'Luca Prova', 'ruolo': 'admin', 'assistente': true,
              'card': {'nuova_spedizione': true, 'preventivo': true, 'ritiri': true, 'spedizioni': true, 'da_confermare': true}}});
          }
          if (p.endsWith('/credito')) return _json({'success': true, 'data': {'attivo': credito, 'saldo': 1186.4}});
          if (p.endsWith('/fatture')) return _json({'success': true, 'data': {'totale_fatture': 3}});
          if (p.contains('pagamenti')) return _json({'success': true, 'data': {'fatture': {'quante': 2, 'totale': 186.4}}});
          if (p.contains('ritiro_mancante')) return _json({'success': true, 'data': null});
          return _json({'success': true, 'data': {'spedizioni': []}});
        }));
  }

  double grandezza(WidgetTester tester, String testo) => tester.widget<Text>(find.text(testo)).style!.fontSize!;

  testWidgets('650: home del cliente, riga Fatture e campanella', (tester) async {
    await home(tester, staff: false);
    expect(find.text('Fatture · 2 da pagare · € 186,40'), findsOneWidget);
    final g = grandezza(tester, 'Spedisci');
    expect(g, lessThan(16));
    expect(grandezza(tester, 'Fatture · 2 da pagare · € 186,40'), g);
    for (final s in ['Spedisci', 'Calcola', 'Ritiro']) {
      expect(tester.widget<Text>(find.text(s)).style!.fontWeight, FontWeight.w400);
    }
    final campanella = tester.widget<Icon>(find.byIcon(Symbols.notifications));
    expect((campanella.fill, campanella.color), (0, const Color(0xFFFFDC5D)));
    // scritta e riquadro centrati in altezza
    final riga = tester.getCenter(find.text('Fatture · 2 da pagare · € 186,40')).dy;
    final riquadro = find.ancestor(of: find.text('Fatture · 2 da pagare · € 186,40'), matching: find.byType(InkWell)).first;
    expect((tester.getCenter(riquadro).dy - riga).abs(), lessThan(0.6));
    // 20 punti fra la riga verde di Traccia e i pulsanti, 16 fra pulsanti e riquadro
    final pulsante = tester.getRect(find.ancestor(of: find.text('Spedisci'), matching: find.byType(InkWell)).first);
    final traccia = tester.getRect(find.ancestor(of: find.byType(TextField), matching: find.byType(Container)).first);
    expect(pulsante.top - traccia.bottom, closeTo(20, 0.1));
    expect(tester.getRect(riquadro).top - pulsante.bottom, closeTo(16, 0.1));
    await foto(tester, 'app_cliente_fatture');
  });

  testWidgets('650: riga del credito', (tester) async {
    await home(tester, staff: false, credito: true, scuro: true);
    expect(find.text('Credito · € 1.186,40'), findsOneWidget);
    expect(grandezza(tester, 'Credito · € 1.186,40'), grandezza(tester, 'Calcola'));
    await foto(tester, 'app_cliente_credito_scuro');
  });

  testWidgets('650: home dello staff, anche su un telefono stretto', (tester) async {
    for (final l in [390.0, 360.0, 320.0]) {
      await home(tester, staff: true, larghezza: l);
      final testi = ['Spedisci', 'Calcola', 'Ritiri', 'Spedizioni', 'Preventivi', 'Incomplete'];
      for (final s in testi) {
        expect(tester.widget<Text>(find.text(s).first).style!.fontSize, lessThan(16), reason: s);
      }
      expect(tester.takeException(), null);
      final su = tester.getRect(find.ancestor(of: find.text('Spedisci'), matching: find.byType(InkWell)).first);
      final giu = tester.getRect(find.ancestor(of: find.text('Preventivi'), matching: find.byType(InkWell)).first);
      expect(giu.top - su.bottom, closeTo(16, 0.1));
      if (l != 360) await foto(tester, l == 390 ? 'app_staff' : 'app_staff_320');
      await tester.pumpWidget(const SizedBox());
    }
  });

  // iPhone SE: logo, contatti, campanella e pulsanti restano dentro i 320 punti
  for (final (nome, credito, scuro) in [('fatture', false, false), ('credito', true, true)]) {
    testWidgets('650: home del cliente a 320 punti, $nome', (tester) async {
      await home(tester, staff: false, credito: credito, scuro: scuro, larghezza: 320);
      expect(tester.takeException(), null);
      for (final s in [CorniceApp.telefono, CorniceApp.email, 'Spedisci', 'Calcola', 'Ritiro']) {
        final r = tester.getRect(find.text(s).first);
        expect((r.left >= 0, r.right <= 320), (true, true), reason: s);
      }
      await foto(tester, 'app_cliente_${nome}_320');
    });
  }
}
