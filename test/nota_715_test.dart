import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:docsparcels_app/widget/indirizzo_google.dart';
import 'package:docsparcels_app/widget/servizio_card.dart';

/// Nota 715: nel preventivo, scelta la citta' (Newton, Stati Uniti), toccando Documenti/Merce o
/// l'imballaggio il cursore tornava sulla citta' e l'elenco dei suggerimenti si riapriva.
/// Pagina con la stessa struttura del preventivo: tocco fuori che chiude la tastiera, campo Citta'
/// coi suggerimenti (la scelta scrive solo «Newton», come AccordoCapCitta), Documenti/Merce, tendina.
final suggerimenti = <String>[];

http.Client server() => MockClient((r) async {
      if (r.url.path.endsWith('/suggerimenti')) {
        suggerimenti.add(r.url.queryParameters['q'] ?? '');
        return http.Response(
            jsonEncode({
              'success': true,
              'suggerimenti': [
                {'id': 'n1', 'testo': 'Newton, MA, USA', 'sotto': ''},
                {'id': 'n2', 'testo': 'Newton, IA, USA', 'sotto': ''},
              ]
            }),
            200);
      }
      return http.Response(
          jsonEncode({
            'success': true,
            'data': {'citta': 'Newton', 'cap': '02458', 'provincia': 'MA', 'nazione': 'US'}
          }),
          200);
    });

class Pagina extends StatefulWidget {
  const Pagina({super.key});
  @override
  State<Pagina> createState() => _PaginaState();
}

class _PaginaState extends State<Pagina> {
  final citta = TextEditingController();
  final cap = TextEditingController();
  bool? documenti;
  int? imballaggio;
  FocusNode? fuocoCitta;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            child: Column(children: [
              IndirizzoGoogle(
                controller: citta,
                codiceNazione: 'US',
                localita: true,
                pubblico: true,
                scelto: (d) {
                  citta.text = '${d['citta']}';
                  cap.text = '${d['cap']}';
                },
                campo: (controller, focus) {
                  fuocoCitta = focus;
                  return TextField(controller: controller, focusNode: focus, key: const Key('citta'));
                },
              ),
              const SizedBox(height: 300),
              ServizioRadio<int>(valore: 1, gruppo: null, testo: 'Privato', onChanged: (_) {}),
              ServizioSceltaDueVoci(
                sinistra: 'Documenti',
                destra: 'Merce',
                scelta: documenti,
                onScelta: (v) => setState(() => documenti = v),
              ),
              DropdownButtonFormField<int>(
                key: const Key('imballaggio'),
                initialValue: imballaggio,
                decoration: const InputDecoration(labelText: 'Imballaggio'),
                items: const [
                  DropdownMenuItem(value: 2, child: Text('Scatola')),
                  DropdownMenuItem(value: 3, child: Text('Busta imbottita')),
                ],
                onChanged: (v) => setState(() => imballaggio = v),
              ),
            ]),
          ),
        ),
      );
}

void main() {
  Future<_PaginaState> monta(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: Pagina()));
    return tester.state<_PaginaState>(find.byType(Pagina));
  }

  Future<void> scriviEScegli(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('citta')));
    await tester.enterText(find.byKey(const Key('citta')), 'Newt');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Newton, MA, USA'), findsOneWidget, reason: 'elenco aperto mentre si scrive');
    await tester.tap(find.text('Newton, MA, USA'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  bool elencoAperto() => find.text('Google').evaluate().isNotEmpty;

  testWidgets('scelta la citta\' dall\'elenco, l\'elenco si chiude e non si riapre da solo', (tester) async {
    await http.runWithClient(() async {
      final p = await monta(tester);
      suggerimenti.clear();
      await scriviEScegli(tester);
      expect(p.citta.text, 'Newton');
      expect(elencoAperto(), isFalse, reason: 'dopo la scelta l\'elenco resta chiuso');
      expect(suggerimenti, ['Newt'], reason: 'la citta\' scritta dalla scelta non e\' una nuova ricerca');
      // poi Merce: il cursore lascia la citta' e l'elenco non torna
      await tester.tap(find.text('Merce'));
      await tester.pumpAndSettle();
      expect(p.fuocoCitta!.hasFocus, isFalse);
      expect(elencoAperto(), isFalse);
      expect(suggerimenti, ['Newt']);
    }, server);
  });

  testWidgets('Documenti/Merce: il cursore non torna sulla citta\', elenco chiuso', (tester) async {
    await http.runWithClient(() async {
      final p = await monta(tester);
      await tester.tap(find.byKey(const Key('citta')));
      await tester.enterText(find.byKey(const Key('citta')), 'Newton');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(p.fuocoCitta!.hasFocus, isTrue);
      await tester.tap(find.text('Merce'));
      await tester.pumpAndSettle();
      expect(p.documenti, isFalse);
      expect(p.fuocoCitta!.hasFocus, isFalse, reason: 'toccando Merce la citta\' perde il cursore');
      expect(elencoAperto(), isFalse);
    }, server);
  });

  for (final scelta in [true, false]) {
    testWidgets('imballaggio dopo la citta\' ${scelta ? 'scelta dall\'elenco' : 'scritta a mano'}: '
        'chiusa la tendina il cursore non torna sulla citta\'', (tester) async {
      await http.runWithClient(() async {
        final p = await monta(tester);
        if (scelta) {
          await scriviEScegli(tester);
        } else {
          await tester.tap(find.byKey(const Key('citta')));
          await tester.enterText(find.byKey(const Key('citta')), 'Newton');
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
        }
        for (final voce in ['Scatola', 'Busta imbottita']) {
          await tester.tap(find.byKey(const Key('imballaggio')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(voce).last);
          await tester.pumpAndSettle();
          expect(p.fuocoCitta!.hasFocus, isFalse, reason: 'dopo «$voce» il cursore non e\' sulla citta\'');
          expect(elencoAperto(), isFalse, reason: 'dopo «$voce» l\'elenco e\' chiuso');
        }
        expect(p.imballaggio, 3);
      }, server);
    });
  }

  testWidgets('azienda/privato: anche il pallino chiude tastiera ed elenco', (tester) async {
    await http.runWithClient(() async {
      final p = await monta(tester);
      await tester.tap(find.byKey(const Key('citta')));
      await tester.enterText(find.byKey(const Key('citta')), 'Newton');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Privato'));
      await tester.pumpAndSettle();
      expect(p.fuocoCitta!.hasFocus, isFalse);
      expect(elencoAperto(), isFalse);
    }, server);
  });

  testWidgets('la ricerca funziona come prima: scrivendo di nuovo l\'elenco si riapre', (tester) async {
    await http.runWithClient(() async {
      final p = await monta(tester);
      await scriviEScegli(tester);
      await tester.tap(find.byKey(const Key('citta')));
      await tester.enterText(find.byKey(const Key('citta')), 'Bost');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(p.fuocoCitta!.hasFocus, isTrue);
      expect(elencoAperto(), isTrue);
    }, server);
  });
}
