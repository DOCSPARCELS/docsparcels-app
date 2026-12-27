import 'dart:io';
import 'dart:ui' as ui;

import 'package:docsparcels_app/servizi/assistenza_remota.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:docsparcels_app/widget/cornice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 714: durante l'assistenza remota un pallino verde piccolo (cuffie col microfono) che si
/// trascina, al posto della barra verde che copriva il menu. Con FOTO=cartella salva le immagini.
final premute = <int>[];
var sotto = 0;

Widget app() => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: Stile.tema(scuro: Platform.environment['TEMA'] == 'scuro'), // nota 714 V3: immagini anche col tema scuro
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, figlio) => RepaintBoundary(
          key: const ValueKey('foto'), child: AssistenzaRemota(child: CorniceApp(child: figlio ?? const SizedBox.shrink()))),
      home: const Pagina(titolo: 'Spedizioni'),
    );

class Pagina extends StatelessWidget {
  const Pagina({super.key, required this.titolo});
  final String titolo;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(toolbarHeight: 64, title: Text(titolo)),
        // tutta la pagina e' un pulsante: se il pallino lasciasse passare il dito, conterebbe
        body: GestureDetector(
          key: const ValueKey('sotto'),
          behavior: HitTestBehavior.opaque,
          onTap: () => sotto++,
          onPanUpdate: (_) => sotto++,
          child: Center(
              child: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Pagina(titolo: 'Altra'))),
                  child: const Text('Apri un\'altra pagina'))),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: 0,
          onDestinationSelected: premute.add,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.local_shipping), label: 'Spedizioni'),
            NavigationDestination(icon: Icon(Icons.request_quote), label: 'Preventivo'),
            NavigationDestination(icon: Icon(Icons.person), label: 'Profilo'),
          ],
        ),
      );
}

Future<void> foto(WidgetTester tester, String nome) async {
  final cartella = Platform.environment['FOTO'];
  if (cartella == null) return;
  // le prove disegnano le ombre come un bordo nero pieno: per le immagini si usano quelle vere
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

const misure = {
  'telefono piccolo 320': Size(320, 568),
  'telefono 390': Size(390, 844),
  'telefono grande 430': Size(430, 932),
  'iPad': Size(1024, 1366),
};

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
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
    premute.clear();
    sotto = 0;
  });

  Future<void> monta(WidgetTester tester, Size misura, {double alto = 47, double basso = 34}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = misura;
    tester.view.padding = FakeViewPadding(top: alto, bottom: basso);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    AssistenzaRemota.sessioneDiProva('Luca');
    await tester.pump();
  }

  final pallino = find.byKey(const ValueKey('pallino_assistenza'));
  Rect zona(WidgetTester tester) => tester.getRect(pallino);
  Rect menu(WidgetTester tester) => tester.getRect(find.byType(NavigationBar));

  void dentro(WidgetTester tester, Size misura, {double sopraA = double.infinity}) {
    final z = zona(tester);
    expect(z.left >= 0 && z.top >= 0 && z.right <= misura.width && z.bottom <= misura.height, isTrue, reason: 'nello schermo: $z');
    expect(z.top >= 47 + 34 + 64, isTrue, reason: 'sotto barra blu e testata: $z');
    expect(z.bottom <= menu(tester).top, isTrue, reason: 'sopra il menu: $z / ${menu(tester)}');
    expect(z.bottom <= sopraA, isTrue, reason: 'sopra $sopraA: $z');
  }

  for (final m in misure.entries) {
    testWidgets('${m.key}: pallino piccolo in alto a destra, il menu si preme tutto', (tester) async {
      await monta(tester, m.value);
      expect(find.text('Assistenza con Luca'), findsNothing, reason: 'niente barra larga');
      final z = zona(tester);
      expect(z.size, const Size(44, 44), reason: 'area del dito 44');
      final visto = tester.getSize(find.descendant(of: pallino, matching: find.byType(Material)));
      // Nota 714 V3: 40 punti, arancione #E8650A, cuffie bianche in proporzione
      expect(visto, const Size(40, 40), reason: 'pallino disegnato 40');
      final disegno = tester.widget<Material>(find.descendant(of: pallino, matching: find.byType(Material)));
      expect(disegno.color, const Color(0xFFE8650A), reason: 'pallino arancione');
      expect(find.descendant(of: pallino, matching: find.byIcon(Icons.headset_mic)), findsOneWidget);
      final cuffie = tester.widget<Icon>(find.descendant(of: pallino, matching: find.byIcon(Icons.headset_mic)));
      expect(cuffie.color, Colors.white);
      expect(cuffie.size, 23, reason: 'cuffie in proporzione (16 su 28)');
      expect(z.right >= m.value.width - 12 && z.top <= 47 + 34 + 64 + 10, isTrue, reason: 'in alto a destra: $z');
      dentro(tester, m.value);
      for (final voce in ['Home', 'Spedizioni', 'Preventivo', 'Profilo']) {
        await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(voce)));
        await tester.pump();
      }
      expect(premute, [0, 1, 2, 3], reason: 'tutte le voci del menu si premono durante l\'assistenza');
    });
  }

  testWidgets('trascinato: resta dove lo si lascia, non apre il riquadro, non preme sotto', (tester) async {
    const misura = Size(390, 844);
    await monta(tester, misura);
    await tester.drag(pallino, const Offset(-200, 250));
    await tester.pumpAndSettle();
    final z = zona(tester);
    expect((z.left - (390 - 4 - 44 - 200)).abs() < 1 && (z.top - (47 + 34 + 64 + 4 + 250)).abs() < 1, isTrue, reason: '$z');
    expect(find.byKey(const ValueKey('riquadro_assistenza')), findsNothing);
    expect(sotto, 0, reason: 'la pagina sotto non ha sentito niente');
    // sul menu in basso torna sopra; oltre i bordi resta dentro
    await tester.drag(pallino, const Offset(0, 900));
    await tester.pumpAndSettle();
    dentro(tester, misura);
    await tester.drag(pallino, const Offset(-900, -900));
    await tester.pumpAndSettle();
    dentro(tester, misura);
    expect(zona(tester).left <= 8, isTrue);
    expect(sotto, 0);
  });

  testWidgets('cambiando pagina e girando lo schermo resta nello stesso punto relativo', (tester) async {
    await monta(tester, const Size(390, 844));
    await tester.drag(pallino, const Offset(-170, 200));
    await tester.pumpAndSettle();
    final prima = zona(tester);
    await tester.tap(find.text('Apri un\'altra pagina'));
    await tester.pumpAndSettle();
    expect(find.text('Altra'), findsOneWidget);
    expect(zona(tester), prima, reason: 'altra pagina, stesso posto');
    tester.view.physicalSize = const Size(844, 390);
    tester.view.padding = const FakeViewPadding(top: 0, bottom: 21);
    await tester.pumpAndSettle();
    final z = zona(tester);
    expect(z.left >= 0 && z.right <= 844 && z.bottom <= menu(tester).top && z.top >= 34 + 64, isTrue, reason: 'orizzontale: $z');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    await tester.pumpAndSettle();
    expect((zona(tester).topLeft - prima.topLeft).distance < 1, isTrue, reason: 'di nuovo verticale: ${zona(tester)} / $prima');
  });

  testWidgets('tastiera aperta: mai sopra la tastiera ne\' sulla barra «Fine»', (tester) async {
    await monta(tester, const Size(390, 844));
    await tester.drag(pallino, const Offset(0, 900)); // in fondo
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    final z = zona(tester);
    expect(z.bottom <= 844 - 336 - CorniceApp.altezzaFine, isTrue, reason: '$z');
    expect(z.top >= 47 + 34 + 64, isTrue);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    dentro(tester, const Size(390, 844));
  });

  testWidgets('tocco: riquadro con «Assistenza con Luca» e «Chiudi»; tocco fuori lo chiude; Chiudi chiude la sessione',
      (tester) async {
    await http.runWithClient(() async {
      await monta(tester, const Size(390, 844));
      await foto(tester, 'pallino_chiuso');
      await tester.tap(pallino);
      await tester.pumpAndSettle();
      expect(find.text('Assistenza con Luca'), findsOneWidget);
      expect(find.text('Chiudi'), findsOneWidget);
      final r = tester.getRect(find.byKey(const ValueKey('riquadro_assistenza')));
      expect(r.left >= 0 && r.right <= 390, isTrue, reason: '$r');
      final riquadro = tester.widget<Material>(find.descendant(
          of: find.byKey(const ValueKey('riquadro_assistenza')), matching: find.byType(Material)).first);
      expect(riquadro.color, const Color(0xFFE8650A), reason: 'nota 714 V3: riquadro arancione (era verde), «Chiudi» bianco');
      await foto(tester, 'pallino_aperto');
      await tester.tapAt(const Offset(40, 600));
      await tester.pumpAndSettle();
      expect(find.text('Assistenza con Luca'), findsNothing, reason: 'un tocco fuori lo richiude');
      expect(sotto, 0, reason: 'il tocco fuori chiude il riquadro, non preme la pagina');
      await tester.tap(pallino);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chiudi'));
      await tester.pumpAndSettle();
      expect(pallino, findsNothing, reason: 'finita l\'assistenza il pallino sparisce');
      expect(find.text('Assistenza con Luca'), findsNothing);
    }, () => MockClient((_) async => http.Response('{"success": true}', 200)));
  });

  testWidgets('320 punti e iPad: anche il riquadro sta nello schermo', (tester) async {
    for (final misura in [const Size(320, 568), const Size(1024, 1366)]) {
      await tester.pumpWidget(const SizedBox());
      await monta(tester, misura);
      await tester.tap(pallino);
      await tester.pumpAndSettle();
      final r = tester.getRect(find.byKey(const ValueKey('riquadro_assistenza')));
      expect(r.left >= 0 && r.right <= misura.width && r.bottom <= misura.height, isTrue, reason: '$misura $r');
      if (misura.width == 320) await foto(tester, 'pallino_aperto_320');
    }
  });

  testWidgets('lettore di schermo: il pallino ha una descrizione', (tester) async {
    final semantica = tester.ensureSemantics();
    await monta(tester, const Size(390, 844));
    expect(find.bySemanticsLabel(RegExp(r'Assistenza remota\. Assistenza con Luca')), findsOneWidget);
    semantica.dispose();
  });
}
