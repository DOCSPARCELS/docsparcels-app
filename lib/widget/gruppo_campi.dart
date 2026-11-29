import 'package:flutter/material.dart';

/// Nota 434 V29: gruppo di campi senza riquadro e senza bordo (ogni campo ha gia' il suo).
/// Prende il posto di CardApp dove raggruppava solo dei campi.
class GruppoCampi extends StatelessWidget {
  const GruppoCampi({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 4, bottom: 4), child: child);
}
