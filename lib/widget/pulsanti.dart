import 'package:flutter/material.dart';

import '../stile.dart';

/// Nota 434 V50 V35: pulsante pieno in leggero rilievo (come i quattro pulsanti della home):
/// luce in alto che sfuma nel colore e ombra morbida sotto. Verde dei pulsanti se non si dice
/// altro; «Spedisci» usa il colore del servizio, «Elimina» il rosso del cestino.
class PulsanteInRilievo extends StatelessWidget {
  const PulsanteInRilievo({
    super.key,
    required this.onPressed,
    required this.child,
    this.colore = Stile.verdePulsanti,
    this.altezza = 48,
    this.larghezza,
    this.padding = const EdgeInsets.symmetric(horizontal: 18),
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Color colore;
  final double altezza;

  /// null = tutta la larghezza disponibile
  final double? larghezza;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final attivo = onPressed != null;
    final base = attivo ? colore : colore.withValues(alpha: 0.45);
    return SizedBox(
      height: altezza,
      width: larghezza,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: Stile.angoli,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(base, Colors.white, 0.14)!, base, base],
            stops: const [0, 0.45, 1],
          ),
          boxShadow: attivo
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 6, offset: const Offset(0, 3))]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: Stile.angoli,
            onTap: onPressed,
            child: Padding(
              padding: padding,
              child: Center(
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
                  child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
