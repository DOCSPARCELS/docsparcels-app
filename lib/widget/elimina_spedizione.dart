import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../admin/testi_admin.dart';

/// Nota 406 e 434 V4: eliminare una spedizione dall'app, uguale nella lista, nella scheda e
/// nella home. Cosa si puo' fare lo dice il server (campo «elimina», stesse regole del sito):
/// 'bozza' e 'da_completare' si eliminano, 'richiesta' manda la richiesta all'assistenza.
enum EsitoEliminazione { eliminata, richiestaInviata, niente }

/// Chiede conferma ed esegue. [testi] sono i testi del sito (elim_conferma, elim_richiesta_inviata).
Future<EsitoEliminazione> eliminaSpedizione(
    BuildContext context, int id, String azione, Map<String, dynamic> testi) async {
  final t = Testi.di(context);
  final richiesta = azione == 'richiesta';
  // Nota 623: la spedizione e' gia' generata, la conferma lo dice chiaro
  final generata = azione == 'staff_generata';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      // nota 434 V6: testo dell'app se il server non lo manda
      icon: generata ? const Icon(Icons.warning_amber_rounded, color: Stile.rosso, size: 44) : null,
      content: Text(
          generata
              ? TestiAdmin.t('conferma_elimina_generata').replaceAll('{n}', '$id')
              : richiesta
                  ? _testo(testi['elim_conferma'], t.t('elim_conferma_riserva'))
                  : t.t('conferma_elimina_bozza'),
          textAlign: TextAlign.center),
      actions: [
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla')))),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Stile.rosso),
              onPressed: () => Navigator.pop(c, true),
              child: Text(t.t('elimina')),
            ),
          ),
        ]),
      ],
    ),
  );
  if (ok != true || !context.mounted) return EsitoEliminazione.niente;
  try {
    if (azione == 'bozza') {
      await Api.eliminaBozza(id);
      return EsitoEliminazione.eliminata;
    }
    if (azione == 'da_completare') {
      await Api.eliminaDaCompletare(id);
      return EsitoEliminazione.eliminata;
    }
    // Nota 617 V3: staff, come la lista del gestionale (permesso «elimina spedizioni»)
    if (azione == 'staff_incompleta') {
      await Api.eliminaIncompletaStaff(id);
      return EsitoEliminazione.eliminata;
    }
    if (generata) {
      await Api.eliminaGenerataStaff(id);
      return EsitoEliminazione.eliminata;
    }
    if (azione == 'staff_bozza') {
      await Api.eliminaBozzaStaff(id);
      return EsitoEliminazione.eliminata;
    }
    final messaggio = await Api.richiediEliminazione(id);
    if (context.mounted) {
      await avvisoEliminazione(context, _testo(messaggio ?? testi['elim_richiesta_inviata'], t.t('elim_richiesta_inviata_riserva')));
    }
    return EsitoEliminazione.richiestaInviata;
  } on ErroreApi catch (e) {
    if (context.mounted) await avvisoEliminazione(context, e.messaggio ?? t.errore(e.codice));
  }
  return EsitoEliminazione.niente;
}

String _testo(dynamic dalServer, String riserva) {
  final s = '${dalServer ?? ''}'.trim();
  return s.isEmpty ? riserva : s;
}

Future<void> avvisoEliminazione(BuildContext context, String testo) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(testo, textAlign: TextAlign.center),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(Testi.di(context).t('chiudi')))],
      ),
    );

/// Nota 652: richiesta partita. La riga prende subito lo stato «Richiesta eliminazione» in arancione,
/// lo stesso che poi manda il server, finche' l'ufficio non la accetta o la rifiuta.
void segnaRichiestaEliminazione(Map<String, dynamic> riga) {
  riga['elimina'] = null;
  riga['eliminazione_richiesta'] = true;
}

/// Nota 652: scritta dello stato, dal server (testi_eliminazione) o dell'app.
String statoRichiestaEliminazione(Testi t, Map<dynamic, dynamic> testi) =>
    _testo(testi['stato_richiesta_elim'], t.t('stato_richiesta_elim'));

/// Sfondo rosso dello scorrimento verso sinistra.
Widget sfondoElimina(BuildContext context) => Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(color: Stile.rosso, borderRadius: Stile.angoli),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.delete_outline, color: Colors.white),
        const SizedBox(width: 6),
        Text(Testi.di(context).t('elimina'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ]),
    );
