import 'dart:convert';

import 'package:flutter/material.dart';

import '../stile.dart';
import '../testi.dart';

/// Nota 434 V29: dati della dogana per la merce fuori dall'Unione Europea, come nel gestionale
/// e nel sito: motivo dell'esportazione e articoli (descrizione, quantita', valore, codice HS,
/// paese d'origine). Sul server finiscono in dogana_service.salva_articoli e nel campo
/// motivo_esportazione, gli stessi del form del sito; da li' il gestionale fa la fattura proforma.
class DatiDogana {
  String? motivo;
  final List<ArticoloDogana> articoli = [ArticoloDogana()];

  void dispose() {
    for (final a in articoli) {
      a.dispose();
    }
  }

  static double numero(String testo) => double.tryParse(testo.trim().replaceAll(',', '.')) ?? 0;

  /// Campi da compilare, con le chiavi dogana_motivo, dogana_descrizione_<i>, ...
  Set<String> mancanti() => {
        if ((motivo ?? '').isEmpty) 'dogana_motivo',
        for (var i = 0; i < articoli.length; i++) ...{
          if (articoli[i].descrizione.text.trim().isEmpty) 'dogana_descrizione_$i',
          if (numero(articoli[i].quantita.text) <= 0) 'dogana_quantita_$i',
          if (numero(articoli[i].valore.text) <= 0) 'dogana_valore_$i',
        },
      };

  double get totale => articoli.fold(0, (s, a) => s + a.totale);

  /// Gli stessi campi che manda il form del sito
  Map<String, dynamic> perServer() => {
        'motivo_esportazione': motivo ?? '',
        'customs_data': jsonEncode([
          for (final a in articoli)
            {
              'descrizione': a.descrizione.text.trim(),
              'quantita': numero(a.quantita.text),
              'prezzo_unitario': numero(a.valore.text),
              'totale_riga': double.parse(a.totale.toStringAsFixed(2)),
              'hs_code': a.hs.text.trim(),
              'paese_origine': a.origine.text.trim().toUpperCase().isEmpty ? 'IT' : a.origine.text.trim().toUpperCase(),
            }
        ]),
      };

  /// Dalla bozza salvata (articoli_doganali e motivo_esportazione)
  void compila(List<Map<String, dynamic>> righe, String? motivoSalvato) {
    if ((motivoSalvato ?? '').trim().isNotEmpty) motivo = motivoSalvato!.trim();
    if (righe.isEmpty) return;
    dispose();
    articoli.clear();
    String testo(dynamic v) => v == null ? '' : '$v'.replaceAll(RegExp(r'\.0+$'), '');
    for (final r in righe) {
      articoli.add(ArticoloDogana()
        ..descrizione.text = testo(r['descrizione'])
        ..quantita.text = testo(r['quantita'])
        ..valore.text = testo(r['prezzo_unitario'])
        ..hs.text = testo(r['hs_code'])
        ..origine.text = testo(r['paese_origine']).isEmpty ? 'IT' : testo(r['paese_origine']));
    }
  }
}

class ArticoloDogana {
  final descrizione = TextEditingController();
  final quantita = TextEditingController(text: '1');
  final valore = TextEditingController();
  final hs = TextEditingController();
  final origine = TextEditingController(text: 'IT');

  double get totale => DatiDogana.numero(quantita.text) * DatiDogana.numero(valore.text);

  void dispose() {
    for (final c in [descrizione, quantita, valore, hs, origine]) {
      c.dispose();
    }
  }
}

class SezioneDogana extends StatefulWidget {
  const SezioneDogana({
    super.key,
    required this.dati,
    required this.motivi,
    required this.mancanti,
    required this.cambiato,
  });

  final DatiDogana dati;

  /// Motivi di esportazione del gestionale: [{id, motivo}]
  final List<Map<String, dynamic>> motivi;
  final Set<String> mancanti;
  final VoidCallback cambiato;

  @override
  State<SezioneDogana> createState() => _SezioneDoganaState();
}

class _SezioneDoganaState extends State<SezioneDogana> {
  InputDecoration _decorazione(String etichetta, String chiave) => InputDecoration(
        labelText: etichetta,
        isDense: true,
        enabledBorder: widget.mancanti.contains(chiave)
            ? const OutlineInputBorder(borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.rosso, width: 2))
            : null,
      );

  Widget _campo(TextEditingController c, String etichetta, String chiave,
          {bool numero = false, int? massimo, bool maiuscole = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          maxLength: massimo,
          keyboardType: numero ? const TextInputType.numberWithOptions(decimal: true) : null,
          textCapitalization: maiuscole ? TextCapitalization.characters : TextCapitalization.sentences,
          onChanged: (_) {
            widget.mancanti.remove(chiave);
            widget.cambiato();
            setState(() {});
          },
          decoration: _decorazione(etichetta, chiave).copyWith(counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final d = widget.dati;
    final motivi = widget.motivi.map((m) => '${m['motivo'] ?? ''}').where((m) => m.isNotEmpty).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t.t('dogana_titolo'),
            style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600, fontSize: 15)),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t.t('dogana_spiegazione'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          initialValue: motivi.contains(d.motivo) ? d.motivo : null,
          isExpanded: true,
          decoration: _decorazione(t.t('dogana_motivo'), 'dogana_motivo'),
          items: [for (final m in motivi) DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis))],
          onChanged: (v) {
            d.motivo = v;
            widget.mancanti.remove('dogana_motivo');
            widget.cambiato();
            setState(() {});
          },
        ),
      ),
      for (var i = 0; i < d.articoli.length; i++) ...[
        Row(children: [
          Expanded(child: Text('${t.t('dogana_articolo')} ${i + 1}', style: TextStyle(color: Stile.grigio))),
          if (d.articoli.length > 1)
            IconButton(
              tooltip: t.t('dogana_togli_articolo'),
              icon: Icon(Icons.close, color: Stile.grigio, size: 20),
              onPressed: () => setState(() {
                d.articoli.removeAt(i).dispose();
                widget.cambiato();
              }),
            )
          else
            const SizedBox(height: 40),
        ]),
        _campo(d.articoli[i].descrizione, t.t('dogana_descrizione'), 'dogana_descrizione_$i', massimo: 120),
        Row(children: [
          Expanded(child: _campo(d.articoli[i].quantita, t.t('dogana_quantita'), 'dogana_quantita_$i', numero: true)),
          const SizedBox(width: 8),
          Expanded(
              child: _campo(d.articoli[i].valore, t.t('dogana_valore_unitario'), 'dogana_valore_$i', numero: true)),
        ]),
        Row(children: [
          Expanded(
              child: _campo(d.articoli[i].hs, t.t('dogana_hs'), 'dogana_hs_$i', massimo: 12)),
          const SizedBox(width: 8),
          Expanded(
              child: _campo(d.articoli[i].origine, t.t('dogana_origine'), 'dogana_origine_$i',
                  massimo: 2, maiuscole: true)),
        ]),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Stile.verdeTesto),
          onPressed: () => setState(() {
            d.articoli.add(ArticoloDogana());
            widget.cambiato();
          }),
          icon: const Icon(Icons.add),
          label: Text(t.t('dogana_aggiungi_articolo')),
        ),
      ),
      Text('${t.t('dogana_totale')}: € ${d.totale.toStringAsFixed(2).replaceAll('.', t.lingua == 'en' ? '.' : ',')}',
          textAlign: TextAlign.right, style: TextStyle(color: context.colori.testo, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
    ]);
  }
}
