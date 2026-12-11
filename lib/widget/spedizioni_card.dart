import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';

/// Nota 434 V50 V35: pezzi comuni della lista «Le mie spedizioni» e del dettaglio.

/// Grigio delle scritte secondarie, come nella home
Color spedizioniTenue(BuildContext c) => c.temaScuro ? const Color(0xFFD0D3D8) : const Color(0xFF6B6F78);

/// '#RRGGBB' del server -> colore; null se manca o non e' valido
Color? spedizioniColore(dynamic esadecimale) {
  final testo = '${esadecimale ?? ''}'.replaceAll('#', '').trim();
  final valore = int.tryParse(testo, radix: 16);
  if (testo.length != 6 || valore == null) return null;
  return Color(0xFF000000 | valore);
}

/// Nota 510 V26: il primo collo della card («Busta · 0,5 kg · 35×25×2 cm»), con l'asterisco se la
/// spedizione ha altri colli; null se il server non lo manda
String? spedizioniPrimoCollo(Map<String, dynamic> r, String lingua) {
  final c = r['primo_collo'];
  if (c is! Map) return null;
  String cifra(dynamic v) {
    final n = v is num ? v : num.tryParse('${v ?? ''}');
    if (n == null || n <= 0) return '';
    final testo = n == n.roundToDouble() ? n.toStringAsFixed(0) : '$n';
    return lingua == 'en' ? testo : testo.replaceAll('.', ',');
  }

  final peso = cifra(c['peso']);
  final misure = [cifra(c['lunghezza']), cifra(c['larghezza']), cifra(c['altezza'])];
  final parti = [
    '${c['imballaggio'] ?? ''}'.trim(),
    if (peso.isNotEmpty) '$peso kg',
    if (misure.every((m) => m.isNotEmpty)) '${misure.join('×')} cm',
  ].where((p) => p.isNotEmpty).toList();
  if (parti.isEmpty) return null;
  final altri = (c['colli'] is num ? c['colli'] as num : 1) > 1;
  return '${parti.join(' · ')}${altri ? ' *' : ''}';
}

/// MOS a gruppi: 5557171 -> 555 7171
String spedizioniMos(dynamic v) {
  final s = '$v';
  return s.length == 7 ? '${s.substring(0, 3)} ${s.substring(3)}' : s;
}

/// Nome del vettore mai tutto maiuscolo: le sigle corte restano (DHL, UPS), FEDEX -> FedEx
String spedizioniVettore(String grezzo) {
  final v = grezzo.trim();
  if (v.toLowerCase() == 'fedex') return 'FedEx';
  if (v.length <= 3) return v.toUpperCase();
  return Api.nomeProprio(v);
}

/// Card con la fascia in alto (data, numero) e il contenuto sotto.
/// Nota 434 V50 V40 V2: [piede] = fascia in fondo (lo stato), con la riga sottile sopra
class SpedizioniCard extends StatelessWidget {
  const SpedizioniCard({super.key, required this.fascia, required this.child, this.onTap, this.piede});

  final Widget? fascia;
  final Widget child;
  final VoidCallback? onTap;
  final Widget? piede;

  @override
  Widget build(BuildContext context) {
    final c = context.colori;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: c.bordo)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (fascia != null)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(color: c.fascia, border: Border(bottom: BorderSide(color: c.bordo))),
              child: fascia,
            ),
          child,
          if (piede != null)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: piede,
            ),
        ]),
      ),
    );
  }
}

/// Nota 434 V50 V40 V2: lo stato in fondo alla card, centrato, in grassetto, nel colore del gestionale
class SpedizioniStato extends StatelessWidget {
  const SpedizioniStato({super.key, required this.stato, required this.colore});

  final String stato;
  final Color colore;

  @override
  Widget build(BuildContext context) => Text(stato,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colore));
}

/// Fascia: data a sinistra, numero (se c'e') al centro. Nota 434 V50 V40 V2: lo stato non sta piu' qui
/// (nella lista va in fondo alla card, nel dettaglio non c'e')
class SpedizioniFascia extends StatelessWidget {
  const SpedizioniFascia({super.key, required this.data, this.numero});

  final String data;
  final String? numero;

  @override
  Widget build(BuildContext context) {
    final testoData = Text(data, style: TextStyle(fontSize: 14, color: spedizioniTenue(context)));
    if (numero == null) return Row(children: [testoData]);
    return Row(children: [
      Expanded(child: Align(alignment: Alignment.centerLeft, child: testoData)),
      Text(numero!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.colori.testo)),
      const Expanded(child: SizedBox.shrink()),
    ]);
  }
}

/// «Da» o «A»: etichetta piccola, nome leggermente in grassetto, sotto le righe in grigio
class SpedizioniLato extends StatelessWidget {
  const SpedizioniLato({super.key, required this.etichetta, required this.nome, required this.righe, this.azione});

  final String etichetta;
  final String nome;
  final List<String> righe;

  /// Icona accanto all'etichetta (es. la mappa nel dettaglio)
  final Widget? azione;

  @override
  Widget build(BuildContext context) {
    final tenue = spedizioniTenue(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(etichetta, style: TextStyle(fontSize: 13, color: tenue)),
        if (azione != null) ...[const SizedBox(width: 4), azione!],
      ]),
      if (nome.isNotEmpty)
        Text(nome,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colori.testo)),
      for (final r in righe.where((r) => r.trim().isNotEmpty))
        Text(r, style: TextStyle(fontSize: 13, color: tenue)),
    ]);
  }
}

/// «Express Worldwide ▪ DHL»: nome del servizio, quadratino del suo colore, vettore
class SpedizioniServizio extends StatelessWidget {
  const SpedizioniServizio(
      {super.key, required this.servizio, required this.vettore, required this.colore, this.grassetto = false, this.aDestra = false});

  final String servizio;
  final String vettore;
  final Color colore;
  final bool grassetto;
  final bool aDestra;

  /// Il nome del servizio senza il vettore in fondo (se il server lo ripete)
  static String senzaVettore(String servizio, String vettore) {
    final s = servizio.trim();
    final v = vettore.trim();
    if (v.isEmpty || s.length <= v.length) return s;
    return s.toLowerCase().endsWith(' ${v.toLowerCase()}') ? s.substring(0, s.length - v.length).trim() : s;
  }

  @override
  Widget build(BuildContext context) {
    final stile = TextStyle(
        fontSize: 14, color: context.colori.testo, fontWeight: grassetto ? FontWeight.w600 : FontWeight.w400);
    final nome = senzaVettore(servizio, vettore);
    final corriere = vettore.trim().isEmpty ? '' : spedizioniVettore(vettore);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: aDestra ? WrapAlignment.end : WrapAlignment.start,
      spacing: 8,
      children: [
        if (nome.isNotEmpty) Text(nome, style: stile),
        if (corriere.isNotEmpty || nome.isNotEmpty)
          Container(width: 14, height: 10, decoration: BoxDecoration(color: colore, borderRadius: Stile.angoli)),
        if (corriere.isNotEmpty) Text(corriere, style: stile),
      ],
    );
  }
}
