import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:docsparcels_app/widget/indirizzo_google.dart';
import 'package:docsparcels_app/widget/servizio_card.dart';

/// Nota 530: «Piazza Navona» non deve diventare «Piazza» (il server ora da' la piazza come via,
/// qui il civico scritto davanti o dietro) e il box dei fornitori dello staff e' la card del cliente.
void main() {
  group('conCivicoScritto', () {
    test('piazze, largo e viale senza civico restano interi', () {
      expect(conCivicoScritto('Piazza Navona', 'Piazza Navona'), 'Piazza Navona');
      expect(conCivicoScritto('Via del Corso', 'via del corso'), 'Via del Corso');
      expect(conCivicoScritto('Largo di Torre Argentina', 'Largo Argentina'), 'Largo di Torre Argentina');
      expect(conCivicoScritto('Viale di Trastevere', 'Viale Trastevere'), 'Viale di Trastevere');
    });

    test('civico scritto dopo', () {
      expect(conCivicoScritto('Piazza Navona', 'Piazza Navona 12'), 'Piazza Navona 12');
      expect(conCivicoScritto('Via del Corso', 'Via del Corso 10/A'), 'Via del Corso 10/A');
      expect(conCivicoScritto('Largo di Torre Argentina', 'Largo Argentina 5, Roma'), 'Largo di Torre Argentina 5');
      expect(conCivicoScritto('Viale di Trastevere', 'Viale Trastevere 108'), 'Viale di Trastevere 108');
    });

    test('civico scritto prima', () {
      expect(conCivicoScritto('Piazza Navona', '12 Piazza Navona'), '12 Piazza Navona');
      expect(conCivicoScritto('Viale di Trastevere', '108 Viale Trastevere'), '108 Viale di Trastevere');
    });

    test('il civico gia\' dato da Google non si raddoppia', () {
      expect(conCivicoScritto('Piazza Navona 12', 'Piazza Navona 12'), 'Piazza Navona 12');
    });
  });

  group('ServizioCard (box dei fornitori dello staff)', () {
    Future<void> monta(WidgetTester tester, Widget card) =>
        tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: card))));

    testWidgets('contenuto sotto, niente Spedisci, freccia', (tester) async {
      await monta(
          tester,
          ServizioCard(
            nome: 'Standard DHL',
            colore: Colors.red,
            prezzo: '€ 33,57',
            scelto: true,
            onTap: () {},
            testoSpedisci: 'Spedisci',
            conSpedisci: false,
            sottotitolo: '3 fornitori',
            aperto: true,
            sotto: const Text('card dei fornitori'),
          ));
      expect(find.text('card dei fornitori'), findsOneWidget);
      expect(find.text('3 fornitori'), findsOneWidget);
      expect(find.text('Spedisci'), findsNothing);
      expect(find.byIcon(Icons.expand_less), findsOneWidget);
    });

    testWidgets('spento = meno luminoso', (tester) async {
      await monta(
          tester,
          ServizioCard(
              nome: 'Espresso', colore: Colors.red, prezzo: '€ 40,70', scelto: false, onTap: () {}, testoSpedisci: '', spento: true));
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, lessThan(1));
    });
  });
}
