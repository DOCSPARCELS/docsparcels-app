import 'package:flutter/material.dart';
import '../stile.dart';

/// Nota 486 V11: avvertenza arancione (come nel gestionale, non un errore) per i telefoni che
/// non sono cellulari sulla consegna al punto. Il numero scritto compare in arancione.
/// [mancanti] = risposta di Api.cellulariMancanti (avviso, numero).
const Color _arancione = Color(0xFFFF9800);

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
