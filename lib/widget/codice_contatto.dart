import 'package:flutter/material.dart';

import '../stile.dart';

/// Nota 550 (dalla 551): il codice del contatto in verde, come nel gestionale (#4CAF50),
/// accanto al nome della societa' (o a destra se il nome e' lungo).
class NomeConCodice extends StatelessWidget {
  const NomeConCodice({super.key, required this.nome, required this.codice, this.stile});

  final String nome;
  final String codice;
  final TextStyle? stile;

  /// Il codice dei clienti occasionali non e' un codice da mostrare
  static bool daMostrare(String codice) => codice.trim().isNotEmpty && codice.trim().toLowerCase() != 'occasionale';

  @override
  Widget build(BuildContext context) {
    final testo = Text(nome, style: stile);
    if (!daMostrare(codice)) return testo;
    return Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
      Flexible(child: testo),
      const SizedBox(width: 8),
      Text(codice.trim(),
          style: TextStyle(color: Stile.verde, fontWeight: FontWeight.w600, fontSize: (stile?.fontSize ?? 15) - 2)),
    ]);
  }
}
