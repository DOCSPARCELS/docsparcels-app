import 'package:flutter/material.dart';

import '../stile.dart';
import '../testi.dart';

/// Nota 434 V26: con UPS il ritiro e' a pagamento. Lo stesso avviso del sito: true con «Sì».
/// [testo] e' la frase del server nella lingua del cliente; senza, quella dell'app.
Future<bool> confermaRitiroUps(BuildContext context, {String? testo}) async {
  final t = Testi.di(context);
  final si = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      title: Text(t.t('attenzione'), textAlign: TextAlign.center),
      content: Text(testo ?? t.t('ritiro_ups_a_pagamento'), textAlign: TextAlign.center),
      actions: [
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla')))),
          const SizedBox(width: 12),
          Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(t.t('si')))),
        ]),
      ],
    ),
  );
  return si == true;
}

/// Nota 434 V26: il ritiro non e' partito (doppione o corriere che rifiuta). [titolo] e [motivo]
/// sono le frasi del server, come sul sito: «Ritiro non prenotato presso il corriere» + il motivo.
Future<void> avvisoRitiroNonPrenotato(BuildContext context, {String? titolo, String? motivo}) {
  final t = Testi.di(context);
  final altro = (motivo ?? '').isNotEmpty ? '\n\n$motivo' : '';
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      icon: Icon(Icons.warning_amber_rounded, color: Stile.grigio, size: 48),
      content: Text('${titolo ?? t.t('es_ritiro_ko')}$altro', textAlign: TextAlign.center),
      actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(t.t('ok')))],
    ),
  );
}
