import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../schermate/profilo.dart';
import '../stile.dart';
import '../testi.dart';

/// Dati del bonifico da copiare (banca, IBAN, BIC, intestatario, importo, causale), come li
/// manda il gestionale: {importo, causale, banca: {nome, iban, bic, intestato_a}}.
/// Lo usano Nuova spedizione (nota 367) e Pagamenti e fatture (nota 369).
class RiquadroBonifico {
  static Future<void> mostra(BuildContext context, Map<String, dynamic> p, {required String titolo}) async {
    final t = Testi.di(context);
    final banca = (p['banca'] as Map?)?.cast<String, dynamic>() ?? {};
    final righe = <List<String>>[
      [t.t('banca'), '${banca['nome'] ?? ''}'],
      ['IBAN', '${banca['iban'] ?? ''}'],
      ['BIC', '${banca['bic'] ?? ''}'],
      [t.t('intestato_a'), '${banca['intestato_a'] ?? ''}'],
      [t.t('importo'), SchermataProfiloState.euro((p['importo'] as num?) ?? 0, t.lingua)],
      [t.t('causale'), '${p['causale'] ?? ''}'],
    ];
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(titolo, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.t('bonifico_testo'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            for (final r in righe)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(r[0], style: TextStyle(color: Stile.grigio, fontSize: 12)),
                subtitle: Text(r[1], style: TextStyle(color: context.colori.testo, fontSize: 14)),
                trailing: IconButton(
                  tooltip: t.t('copia'),
                  icon: const Icon(Icons.copy, size: 18, color: Stile.verde),
                  // Nota 434 V6: si dice «Copiato»; l'importo si copia senza «€», come lo vuole la banca
                  onPressed: () async {
                    var testo = r[1].replaceAll(' ', r[0] == 'IBAN' ? '' : ' ');
                    if (testo.trim().startsWith('€')) testo = testo.replaceAll('€', '').trim();
                    await Clipboard.setData(ClipboardData(text: testo));
                    if (c.mounted) {
                      ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(
                          content: Text(t.t('copiato'), textAlign: TextAlign.center),
                          duration: const Duration(seconds: 2)));
                    }
                  },
                ),
              ),
          ]),
        ),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(t.t('ok')))],
      ),
    );
  }
}
