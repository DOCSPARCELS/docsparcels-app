import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:docsparcels_app/admin/assistente.dart';
import 'package:docsparcels_app/admin/testi_admin.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/servizi/misura.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/widget/misura_scatola.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 655 (costi: Face ID o password) e nota 658 (misura col mirino, come l'app Misure).
/// Con FOTO=cartella salva anche le immagini.
http.Response _json(Object corpo, [int stato = 200]) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), stato,
    headers: {'content-type': 'application/json; charset=utf-8'});

typedef V = List<double>;
V _meno(V a, V b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
V _uno(V a) {
  final l = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
  return [a[0] / l, a[1] / l, a[2] / l];
}

V _croce(V a, V b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
double _per(V a, V b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

/// Il fotogramma di un telefono in [occhio] che punta [bersaglio], con il piano del tavolo a y = [tavolo]
Map<String, dynamic> punta(V occhio, V bersaglio, {double tavolo = 0, double aspetto = 390 / 844, bool piano = true}) {
  final z = _uno(_meno(bersaglio, occhio)), x = _uno(_croce(z, [0, 1, 0])), y = _croce(x, z);
  final fy = 1 / math.tan(30 * math.pi / 180), fx = fy / aspetto;
  const n = 0.05, l = 20.0;
  // proiezione × vista, per colonne
  final vista = [for (final r in [x, y, [-z[0], -z[1], -z[2]]]) [...r, -_per(r, occhio)], [0.0, 0.0, 0.0, 1.0]];
  final proiezione = [
    [fx, 0.0, 0.0, 0.0], [0.0, fy, 0.0, 0.0], [0.0, 0.0, (l + n) / (n - l), 2 * l * n / (n - l)], [0.0, 0.0, -1.0, 0.0] //
  ];
  final t = (tavolo - occhio[1]) / z[1];
  return {
    'segue': true,
    'matrice': [
      for (var c = 0; c < 4; c++)
        for (var r = 0; r < 4; r++) [for (var k = 0; k < 4; k++) proiezione[r][k] * vista[k][c]].reduce((a, b) => a + b)
    ],
    'occhio': occhio,
    'verso': z,
    if (piano && t > 0) 'superficie': [for (var k = 0; k < 3; k++) occhio[k] + z[k] * t],
  };
}

void _telefono({required bool puo}) {
  MisuraScatola.dimentica();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('docsparcels/misura'),
      (c) async => c.method == 'stato' ? {'disponibile': puo, 'lidar': false} : 'ok');
}

Widget casa(Widget figlio) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: false),
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, f) => RepaintBoundary(key: const ValueKey('foto'), child: f),
      home: figlio,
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
    final m = FontLoader('Montserrat');
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      m.addFont(rootBundle.load('assets/font/Montserrat-$p.ttf'));
    }
    await m.load();
    await (FontLoader('packages/material_symbols_icons/MaterialSymbolsOutlined')
          ..addFont(rootBundle.load('packages/material_symbols_icons/lib/fonts/MaterialSymbolsOutlined.ttf')))
        .load();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
    ConversazioneAssistente.azzera();
    MisuraScatola.dimentica();
  });

  group('658, calcolo', () {
    FotogrammaMisura f(V o, V b, {bool piano = true}) => FotogrammaMisura(punta(o, b, piano: piano));

    MisureScatola? gira(double lungo, double largo, double alto, V occhio) {
      // angoli in basso: sinistra, vicino, destra; poi in cima al terzo
      final angoli = [[-lungo, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, -largo], [0.0, alto, -largo]];
      final segnati = <V>[];
      for (final a in angoli) {
        final m = MisuraScatola.mirino(segnati, f(occhio, a));
        expect(m.perche, null, reason: '${segnati.length}');
        segnati.add(m.punto!);
      }
      return MisuraScatola.misure(segnati);
    }

    test('scatola grande, e un pacchetto di sigarette', () {
      expect(gira(0.40, 0.30, 0.25, [0.5, 0.6, 0.6]), (lunghezza: 40, larghezza: 30, altezza: 25));
      expect(gira(0.30, 0.40, 1.00, [0.8, 1.4, 1.2]), (lunghezza: 40, larghezza: 30, altezza: 100));
      expect(gira(0.088, 0.055, 0.023, [0.12, 0.2, 0.2]), (lunghezza: 9, larghezza: 6, altezza: 3)); // per eccesso
    });
    test('sempre per eccesso', () {
      expect([for (final m in [0.25, 0.252, 0.259, 0.2503, 0.001]) MisuraScatola.centimetri(m)], [25, 26, 26, 25, 1]);
    });
    test('dove non si puo\' segnare lo dice', () {
      String? perche(List<V> punti, V o, V b, {bool piano = true}) => MisuraScatola.mirino(punti, f(o, b, piano: piano)).perche;
      expect(MisuraScatola.mirino([], FotogrammaMisura({'segue': false})), (punto: null, perche: 'misura_muovi'));
      expect(perche([], [0.3, 0.4, 0.3], [0, 0, 0], piano: false), 'misura_muovi');
      expect(perche([], [0.05, 0.1, 0.05], [0, 0, 0]), 'misura_vicino');
      expect(perche([], [4, 3, 4], [0, 0, 0]), 'misura_lontano');
      final uno = [[-0.4, 0.0, 0.0]], due = [...uno, [0.0, 0.0, 0.0]], tre = [...due, [0.0, 0.0, -0.3]];
      expect(perche(uno, [0.5, 0.6, 0.6], [0, 0.7, 0]), 'misura_dall_alto');
      expect(perche(uno, [0.5, 0.6, 0.6], [-0.4, 0, 0]), 'misura_spostati');
      expect(perche(due, [0.5, 0.6, 0.6], [-0.2, 0, -0.2]), 'misura_squadra');
      expect(perche(tre, [0.01, 0.8, -0.3], [0, 0, -0.3]), 'misura_di_lato');
      expect(perche(tre, [0.5, 0.6, 0.6], [0.3, 0.1, 0]), 'misura_spigolo');
    });
    test('il punto sotto il mirino si vede al centro dello schermo', () {
      final o = f([0.5, 0.6, 0.6], [0.1, 0, 0.2]).sulloSchermo([0.1, 0, 0.2], const Size(390, 844))!;
      expect((o - const Offset(195, 422)).distance, lessThan(0.01));
    });
  });

  testWidgets('658: quattro angoli col «+», indietro, misure e «Usa queste misure»', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late void Function(Map<String, dynamic>) manda;
    Object? esito;
    await tester.pumpWidget(casa(Builder(
        builder: (c) => TextButton(
            onPressed: () async => esito = await Navigator.of(c).push(MaterialPageRoute(
                builder: (_) => SchermataMisuraScatola(vistaFinta: (f) {
                      manda = f;
                      return const ColoredBox(color: Color(0xFF6B7B86), child: SizedBox.expand());
                    }))),
            child: const Text('apri')))));
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    const occhio = [0.5, 0.6, 0.6];
    final piu = find.byKey(const ValueKey('misura_piu'));
    Future<void> mira(V p, {V da = occhio}) async {
      for (var i = 0; i < 3; i++) {
        manda(punta(da, p));
        await tester.pump(const Duration(milliseconds: 30));
      }
    }

    expect(find.textContaining('Muovi piano'), findsOneWidget);
    await tester.tap(piu); // niente sotto il mirino: non segna
    await mira([-0.4, 0, 0]);
    await tester.pump(const Duration(seconds: 5));
    expect(find.textContaining('1 / 4'), findsOneWidget);
    await foto(tester, 'misura_1');
    await tester.tap(piu);
    await mira([0.2, 0, 0]);
    expect(find.textContaining('2 / 4'), findsOneWidget);
    await tester.tap(piu);
    await mira([0.2, 0, -0.1]);
    expect(find.textContaining('3 / 4'), findsOneWidget);
    await tester.tap(find.byTooltip("Togli l'ultimo angolo")); // sbagliato: si rifa' solo quello
    await mira([0, 0, 0]);
    expect(find.textContaining('2 / 4'), findsOneWidget);
    await foto(tester, 'misura_2');
    await tester.tap(piu);
    await mira([0, 0, -0.298]);
    await tester.tap(piu);
    await mira([0, 0.252, -0.298]);
    expect(find.textContaining('4 / 4'), findsOneWidget);
    await foto(tester, 'misura_4');
    await tester.tap(piu);
    await tester.pumpAndSettle();
    expect(find.text('Misure trovate'), findsOneWidget);
    expect([for (final c in tester.widgetList<TextField>(find.byType(TextField))) c.controller!.text], ['40', '30', '26']);
    await foto(tester, 'misura_fine');
    await tester.tap(find.text('Usa queste misure'));
    await tester.pumpAndSettle();
    expect(esito, (lunghezza: 40, larghezza: 30, altezza: 26));
  });

  testWidgets('658: se non riesce lo dice e si scrivono a mano', (tester) async {
    late void Function(Map<String, dynamic>) manda;
    Object? esito;
    await tester.pumpWidget(casa(Builder(
        builder: (c) => TextButton(
            onPressed: () async => esito = await Navigator.of(c).push(MaterialPageRoute(
                builder: (_) => SchermataMisuraScatola(vistaFinta: (f) {
                      manda = f;
                      return const SizedBox.expand();
                    }))),
            child: const Text('apri')))));
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    manda({'segue': false});
    await tester.pump(const Duration(seconds: 21));
    expect(find.textContaining('scrivi le misure a mano'), findsOneWidget);
    await tester.tap(find.byTooltip('Scrivi le misure'));
    await tester.pumpAndSettle();
    expect([for (final c in tester.widgetList<TextField>(find.byType(TextField))) c.controller!.text], ['', '', '']);
    await tester.tap(find.text('Usa queste misure')); // vuote: non si inventa niente
    await tester.pump();
    expect(esito, null);
    expect(find.textContaining('da 1 a 400'), findsOneWidget);
    for (final (i, v) in ['12', '8', '5'].indexed) {
      await tester.enterText(find.byType(TextField).at(i), v);
    }
    await tester.tap(find.text('Usa queste misure'));
    await tester.pumpAndSettle();
    expect(esito, (lunghezza: 12, larghezza: 8, altezza: 5));
  });

  testWidgets('658: dove il telefono non può, «Misura» lo dice', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    _telefono(puo: false);
    await tester.pumpWidget(casa(Scaffold(body: PulsanteMisura(onMisure: (_) {}))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Misura'));
    await tester.pump();
    expect(find.textContaining('non può misurare con la fotocamera'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('655: password dei costi, sbagliata e poi giusta, mai fra i messaggi', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final mandati = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(casa(const SchermataAssistente()));
      await tester.enterText(find.byType(TextField), 'quanto ci costa?');
      await tester.tap(find.byTooltip(TestiAdmin.t('invia')));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100))); // risposta di local_auth
      await tester.pumpAndSettle();
      final campo = find.descendant(of: find.byType(SbloccaCosti), matching: find.byType(TextField));
      expect(tester.widget<TextField>(campo).obscureText, true);
      expect(find.text('Face ID o impronta'), findsNothing); // telefono senza: solo la password
      await tester.enterText(campo, 'sbagliata');
      await tester.tap(find.text('Mostra i costi'));
      await tester.pumpAndSettle();
      expect(find.text('Password non corretta'), findsOneWidget);
      await foto(tester, 'costi_password');
      await tester.enterText(campo, 'parola-finta');
      await tester.tap(find.text('Mostra i costi'));
      await tester.pumpAndSettle();
    }, () => MockClient((r) async {
          final c = (jsonDecode(r.body) as Map).cast<String, dynamic>();
          mandati.add(c);
          if (c['password'] == 'sbagliata') {
            return _json({'success': false, 'codice': 'password_sbagliata', 'error': 'Password non corretta'}, 403);
          }
          return _json({'success': true, 'data': {
            'conversazione': 5, 'turno': c['turno'],
            'testo': c['azione'] == 'costi' ? 'Costa 5 euro.' : "Serve l'autorizzazione.",
            'chiedi': c['azione'] == 'costi' ? null : 'costi', //
          }});
        }));
    expect([for (final m in mandati) (m['azione'], m['password'], m['testo'])],
        [(null, null, 'quanto ci costa?'), ('costi', 'sbagliata', 'Mostrami i costi'), ('costi', 'parola-finta', 'Mostrami i costi')]);
    expect(find.text('Costa 5 euro.'), findsOneWidget);
    expect([for (final b in ConversazioneAssistente.battute) b.testo],
        ['quanto ci costa?', "Serve l'autorizzazione.", 'Mostrami i costi', 'Costa 5 euro.']);
  });

  testWidgets('655: con Face ID si sceglie una delle due', (tester) async {
    ({bool biometria, String password})? scelta;
    await tester.pumpWidget(casa(Builder(
        builder: (c) => TextButton(
            onPressed: () async => scelta = await showDialog(context: c, builder: (_) => const SbloccaCosti(biometria: true)),
            child: const Text('apri')))));
    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    expect(find.text('Password dei costi'), findsOneWidget);
    await foto(tester, 'costi_scelta');
    await tester.tap(find.text('Face ID o impronta'));
    await tester.pumpAndSettle();
    expect(scelta, (biometria: true, password: ''));
  });
}
