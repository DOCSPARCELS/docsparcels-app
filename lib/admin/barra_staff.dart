import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../widget/barra.dart';
import 'testi_admin.dart';
import '../schermate/le_mie_spedizioni.dart';

/// Nota 510 V3: barra delle schermate di admin e operatori. E' la barra dell'app dei clienti
/// ([barraApp]) con in piu' la lente Trova, in tutte le schermate dello staff.
PreferredSizeWidget barraStaff(BuildContext context,
        {String? titolo, String? prefisso, List<Widget>? azioni, bool conTrova = true}) =>
    barraApp(context, titolo: titolo, prefisso: prefisso, azioni: [if (conTrova) const LenteTrova(), ...?azioni]);

/// La lente: apre Trova (MOS, AWB, telefono, società), come la lente del gestionale.
class LenteTrova extends StatelessWidget {
  const LenteTrova({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: TestiAdmin.t('trova'),
        icon: const Icon(Symbols.search),
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SchermataLeMieSpedizioni(modo: ModoElenco.trova))),
      );
}
