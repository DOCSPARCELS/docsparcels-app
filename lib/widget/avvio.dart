import 'dart:async';

import 'package:flutter/material.dart';

/// Nota 434 V29: a ogni apertura dell'app, per 3 secondi, solo il mappamondo verde su bianco
/// (come la schermata di avvio del telefono). Sotto intanto l'app parte e carica i dati.
class VeloAvvio extends StatefulWidget {
  const VeloAvvio({super.key, required this.child, this.durata = const Duration(seconds: 3)});

  final Widget child;
  final Duration durata;

  @override
  State<VeloAvvio> createState() => _VeloAvvioState();
}

class _VeloAvvioState extends State<VeloAvvio> {
  bool _visibile = true;
  bool _tolto = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.durata, () {
      if (mounted) setState(() => _visibile = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_tolto) return widget.child;
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          ignoring: !_visibile,
          child: AnimatedOpacity(
            opacity: _visibile ? 1 : 0,
            duration: const Duration(milliseconds: 350),
            onEnd: () {
              if (!_visibile && mounted) setState(() => _tolto = true);
            },
            child: ColoredBox(
              color: Colors.white,
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.6,
                  child: Image.asset('assets/immagini/globo_avvio_android12.png', fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
