import 'package:flutter/material.dart';
import '../stile.dart';
import '../testi.dart';

/// Nota 486 V11: avvertenza arancione (come nel gestionale, non un errore) per i telefoni che
/// non sono cellulari sulla consegna al punto. Il numero scritto compare in arancione.
/// [mancanti] = risposta di Api.cellulariMancanti (avviso, numero).
const Color _arancione = Color(0xFFFF9800);

/// Nota 617 V3: controllo del cellulare del destinatario nell'app, per QUALUNQUE servizio
/// (il server lo chiede obbligatorio solo per alcuni servizi, es. la consegna al punto).
/// Italia: un cellulare (inizia con 3) deve avere 9 o 10 cifre (come servizi_point.e_cellulare);
/// 9 cifre = avvertenza «Sì, è questo / No, correggo» che non blocca; troppo corto o troppo lungo
/// = blocca. Nota 623 V2: un telefono fisso (o un altro numero che non e' un cellulare) passa:
/// il cellulare e' obbligatorio solo col point, e lo chiede il server (Api.cellulariMancanti).
/// Estero: da 6 a 15 cifre (lunghezza massima di un numero internazionale).
/// Ritorna le voci nella stessa forma della risposta di Api.cellulariMancanti.
List<Map<String, dynamic>> cellulareDestinatario(String numero, String nazione, Testi t) =>
    cellulareSezione(numero, nazione, t, sezione: 'dest');

/// Nota 623: la stessa regola anche per il cellulare del mittente ([sezione] 'mitt' o 'dest')
List<Map<String, dynamic>> cellulareSezione(String numero, String nazione, Testi t, {required String sezione}) {
  final mittente = sezione == 'mitt';
  final scritto = numero.trim();
  if (scritto.isEmpty) return []; // il campo vuoto e' gia' rosso come obbligatorio
  final italia = nazione.trim().isEmpty || nazione.trim().toUpperCase() == 'IT';
  var cifre = scritto.replaceAll(RegExp(r'\D'), '');
  if (italia) {
    if (cifre.startsWith('0039')) {
      cifre = cifre.substring(4);
    } else if (cifre.startsWith('39') && cifre.length > 10) {
      cifre = cifre.substring(2);
    }
  } else if (cifre.startsWith('00')) {
    cifre = cifre.substring(2);
  }
  // Nota 623 V2: in Italia si controllano solo i cellulari; il fisso (es. 069571086) passa
  if (italia && !cifre.startsWith('3')) return [];
  final valido = italia
      ? cifre.length >= 9 && cifre.length <= 10
      : cifre.length >= 6 && cifre.length <= 15;
  final base = {'ruolo': mittente ? 'mittente' : 'destinatario', 'sezione': sezione, 'numero': scritto};
  if (!valido) {
    return [
      {
        ...base,
        'bordo': t.t(mittente ? 'cellulare_bordo_mitt' : 'cellulare_bordo_dest'),
        'avviso': t.t(mittente ? 'cellulare_mitt_non_valido' : 'cellulare_dest_non_valido').replaceAll('{numero}', scritto),
      }
    ];
  }
  if (italia && cifre.length == 9) {
    return [
      {
        ...base,
        'solo_avviso': true,
        'avviso': t.t('cellulare_nove_cifre').replaceAll('{numero}', scritto),
        'si': t.t('si_e_questo'),
        'no': t.t('no_correggo'),
      }
    ];
  }
  return [];
}

/// Nota 617 V3: voci del server (regola dei servizi) piu' il controllo dell'app; nota 623: su
/// mittente e destinatario vale il controllo dell'app, per la sezione dove ha trovato qualcosa.
List<Map<String, dynamic>> unisciCellulari(List<Map<String, dynamic>> server, List<Map<String, dynamic>> locale) {
  final sezioni = locale.map((m) => m['sezione']).toSet();
  return [
    ...server.where((m) => !sezioni.contains(m['sezione'])),
    ...locale,
  ];
}

/// Nota 486 V13: le voci che bloccano (numero che non e' un cellulare)
List<Map<String, dynamic>> cellulariBloccanti(List<Map<String, dynamic>> voci) =>
    voci.where((m) => m['solo_avviso'] != true).toList();

/// Nota 486 V13 / 488: cellulari di 9 cifre non ancora confermati con «Si', e' questo»
List<Map<String, dynamic>> avvertenzeNuove(List<Map<String, dynamic>> voci, Set<String> avvertiti) =>
    voci.where((m) => m['solo_avviso'] == true && !avvertiti.contains('${m['sezione']}|${m['numero']}')).toList();

/// Nota 488: numeri confermati, non si richiedono piu' in questa spedizione
void segnaAvvertiti(List<Map<String, dynamic>> voci, Set<String> avvertiti) =>
    avvertiti.addAll(voci.map((m) => '${m['sezione']}|${m['numero']}'));

/// Nota 488: «Sei sicuro che il cellulare abbia 9 cifre?» con «Si', e' questo» (true) e
/// «No, correggo» (false). Il numero in arancione come nel gestionale.
Future<bool> confermaNoveCifre(BuildContext context, List<Map<String, dynamic>> avvertenze,
    {required String titolo}) async {
  final si = '${avvertenze.first['si'] ?? 'Sì, è questo'}';
  final no = '${avvertenze.first['no'] ?? 'No, correggo'}';
  final scelta = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      icon: const Icon(Icons.error_outline, color: _arancione, size: 36),
      title: Text(titolo, textAlign: TextAlign.center),
      content: Text.rich(TextSpan(children: _spans(avvertenze)), textAlign: TextAlign.center),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(no)),
        ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(si)),
      ],
    ),
  );
  return scelta == true;
}

Future<void> mostraAvvisoCellulari(BuildContext context, List<Map<String, dynamic>> mancanti,
    {required String titolo, required String ok}) {
  final spans = _spans(mancanti);
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      icon: const Icon(Icons.error_outline, color: _arancione, size: 36),
      title: Text(titolo, textAlign: TextAlign.center),
      content: Text.rich(TextSpan(children: spans), textAlign: TextAlign.center),
      actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(ok))],
    ),
  );
}

/// I testi degli avvisi col numero scritto in arancione
List<InlineSpan> _spans(List<Map<String, dynamic>> mancanti) {
  final spans = <InlineSpan>[];
  for (var i = 0; i < mancanti.length; i++) {
    if (i > 0) spans.add(const TextSpan(text: '\n\n'));
    final avviso = '${mancanti[i]['avviso'] ?? ''}';
    final numero = '${mancanti[i]['numero'] ?? ''}';
    final pos = numero.isEmpty ? -1 : avviso.indexOf(numero);
    if (pos < 0) {
      spans.add(TextSpan(text: avviso));
    } else {
      spans
        ..add(TextSpan(text: avviso.substring(0, pos)))
        ..add(TextSpan(text: numero, style: const TextStyle(color: _arancione, fontWeight: FontWeight.w600)))
        ..add(TextSpan(text: avviso.substring(pos + numero.length)));
    }
  }
  return spans;
}
