import 'package:flutter/material.dart';

import '../schermate/sblocco.dart';
import '../servizi/notifiche.dart';

/// Nota 510 V3: per admin e operatori Face ID o impronta a ogni apertura dell'app. All'avvio ci
/// pensa main.dart; qui si richiede lo sblocco anche quando l'app torna in primo piano dopo
/// essere rimasta in sottofondo (oltre [_tolleranza]: il riquadro di Face ID stesso manda l'app
/// in pausa per un attimo e non deve richiedere un altro sblocco).
class BloccoStaff with WidgetsBindingObserver {
  BloccoStaff._();

  static final _istanza = BloccoStaff._();
  static bool _attivo = false;
  static DateTime? _inSottofondoDal;
  static const _tolleranza = Duration(seconds: 30);

  static void attiva() {
    if (_attivo) return;
    _attivo = true;
    WidgetsBinding.instance.addObserver(_istanza);
  }

  static void disattiva() {
    if (!_attivo) return;
    _attivo = false;
    _inSottofondoDal = null;
    WidgetsBinding.instance.removeObserver(_istanza);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final stato = state;
    if (stato == AppLifecycleState.paused || stato == AppLifecycleState.hidden) {
      _inSottofondoDal ??= DateTime.now();
    } else if (stato == AppLifecycleState.resumed) {
      final dal = _inSottofondoDal;
      _inSottofondoDal = null;
      if (dal == null || DateTime.now().difference(dal) < _tolleranza) return;
      // la home staff riattiva il blocco dopo lo sblocco
      disattiva();
      Notifiche.navigatore.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const SchermataSblocco()), (_) => false);
    }
  }
}
