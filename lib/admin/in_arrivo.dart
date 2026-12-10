import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../stile.dart';
import 'barra_staff.dart';
import 'testi_admin.dart';

/// Nota 510 V3: le card dei passi successivi (Spedizioni, Da confermare, Contatti...) per ora
/// aprono questa schermata.
class SchermataInArrivo extends StatelessWidget {
  const SchermataInArrivo({super.key, required this.titolo});

  final String titolo;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barraStaff(context, titolo: titolo),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Symbols.construction, size: 56, color: Stile.verdeTesto),
              const SizedBox(height: 16),
              Text(TestiAdmin.t('in_arrivo'),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Stile.verdeTesto)),
              const SizedBox(height: 8),
              Text(TestiAdmin.t('in_arrivo_testo'), textAlign: TextAlign.center),
            ]),
          ),
        ),
      );
}
