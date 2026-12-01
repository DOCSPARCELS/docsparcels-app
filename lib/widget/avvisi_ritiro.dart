import 'package:flutter/material.dart';

import '../stile.dart';
import '../testi.dart';
import 'pulsanti.dart';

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
/// sono le frasi del server, come sul sito.
/// Nota 434 V50 V35: triangolino arancione, titolo «Spedizione generata senza ritiro», sotto la frase
/// del server (ritiro gia' esistente; se il corriere rifiuta, «Ritiro non prenotato presso il
/// corriere»), il [numero] della spedizione generata e «Ok» verde.
Future<void> avvisoRitiroNonPrenotato(BuildContext context, {String? titolo, String? motivo, String? numero}) {
  final t = Testi.di(context);
  final frase = (motivo ?? '').isNotEmpty ? motivo! : (titolo ?? t.t('es_ritiro_ko'));
  final mos = (numero ?? '').trim();
  final gruppi = mos.length == 7 ? '${mos.substring(0, 3)} ${mos.substring(3)}' : mos;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      backgroundColor: c.colori.fascia,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      icon: const Icon(Icons.warning_amber_rounded, color: Stile.matita, size: 52),
      title: Text(t.t('spedizione_senza_ritiro'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.colori.testo)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(frase, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.colori.testo)),
        if (gruppi.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(t.t('spedizione_numero').replaceAll('{n}', gruppi),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.colori.testo)),
        ],
      ]),
      actions: [
        PulsanteInRilievo(
          onPressed: () => Navigator.pop(c),
          child: Text(t.t('ok'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}
