import 'package:flutter/material.dart';

import '../schermate/profilo.dart' show SchermataProfiloState;
import '../servizi/api.dart';
import '../stile.dart';
import '../widget/barra.dart';
import '../widget/spedizioni_card.dart';
import '../widget/striscia_servizio.dart';
import 'home_staff.dart';
import 'testi_admin.dart';

/// Nota 510 V8/V9: le card dei fornitori del box del servizio, come nel gestionale (solo staff).
/// Si leggono quelle salvate (GET /api/spedizione/quotazioni_fornitori/<id>), con il costo d'acquisto
/// e la vendita. Si sceglie il fornitore e si preme Conferma: le stesse chiamate del gestionale
/// (PATCH set-fornitore, poi POST /api/genera-spedizione-fornitore, che crea l'etichetta vera).
/// Nota 510 V12: come nel gestionale, un riquadro per servizio con dentro le card dei suoi
/// fornitori. I dati sono gli stessi del gestionale (gia' raggruppati per servizio dal server):
/// servizi dal prezzo di vendita piu' basso (renderizzaBoxServizi), card dal prezzo d'acquisto
/// piu' basso (renderTariffeCompatte). Il servizio della spedizione e' aperto e segnato.
class SchermataFornitori extends StatefulWidget {
  const SchermataFornitori({super.key, required this.spedizioneId, required this.generata, this.servizio});

  final int spedizioneId;

  /// Nome del servizio della spedizione (quello del gestionale), per aprirne il riquadro
  final String? servizio;

  /// Spedizione gia' generata: le card si vedono, ma non si conferma piu'
  final bool generata;

  @override
  State<SchermataFornitori> createState() => _SchermataFornitoriState();
}

class _SchermataFornitoriState extends State<SchermataFornitori> {
  /// (id del servizio, card)
  List<(String, Map<String, dynamic>)> _card = [];

  /// Nota 510 V12: i riquadri dei servizi, nell'ordine del gestionale
  List<_Servizio> _servizi = [];
  final Set<String> _aperti = {};
  String? _salvateIl;
  bool _attesa = true;
  bool _invio = false;
  String? _errore;
  Map<String, dynamic>? _scelta;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final r = await Api.quotazioniFornitori(widget.spedizioneId);
      final per = ((r['tariffe_per_servizio'] as Map?) ?? {}).cast<String, dynamic>();
      final servizi = <_Servizio>[];
      for (final e in per.entries) {
        final card = ((e.value as List?) ?? []).cast<Map<String, dynamic>>().toList();
        if (card.isEmpty) continue;
        // dentro il riquadro: dal prezzo d'acquisto piu' basso, come nel gestionale
        card.sort((a, b) => _num(a['prezzo']).compareTo(_num(b['prezzo'])));
        final primo = card.first;
        servizi.add(_Servizio(
          id: e.key,
          nome: '${primo['servizio_interno'] ?? ''}'.trim(),
          colore: StrisciaServizio.daTesto(primo['servizio_colore']),
          vendita: primo['tariffa_vendita'],
          card: card,
        ));
      }
      // i riquadri: dal prezzo di vendita piu' basso, come i box del gestionale
      servizi.sort((a, b) => _num(a.vendita).compareTo(_num(b.vendita)));
      final card = <(String, Map<String, dynamic>)>[
        for (final sv in servizi)
          for (final c in sv.card) (sv.id, c),
      ];
      final scelta = card.where((c) => c.$2['scelta'] == true || c.$2['scelta'] == 1).firstOrNull;
      final proprio = servizi.where(_dellaSpedizione).firstOrNull;
      if (!mounted) return;
      setState(() {
        _servizi = servizi;
        _card = card;
        _salvateIl = r['salvate_il'] as String?;
        _scelta = scelta?.$2;
        _aperti
          ..clear()
          ..addAll([if (proprio != null) proprio.id, if (scelta != null) scelta.$1]);
        // servizio della spedizione non trovato e nessuna scelta: tutto aperto
        if (_aperti.isEmpty) _aperti.addAll(servizi.map((s) => s.id));
      });
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? TestiAdmin.t('errore_caricamento'));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  String _quanti(_Servizio s) =>
      TestiAdmin.t(s.card.length == 1 ? 'fornitori_1' : 'fornitori_n').replaceAll('{n}', '${s.card.length}');

  bool _dellaSpedizione(_Servizio s) =>
      (widget.servizio ?? '').trim().isNotEmpty && s.nome.toLowerCase() == widget.servizio!.trim().toLowerCase();

  static num _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

  String _euro(dynamic v) => SchermataProfiloState.euro(_num(v), 'it');

  /// Conferma: salva il fornitore scelto e genera la spedizione col fornitore (come «Genera»)
  Future<void> _conferma() async {
    final c = _scelta;
    if (c == null) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text('${TestiAdmin.t('conferma_domanda')}\n${c['corriere'] ?? ''} · ${c['servizio'] ?? ''}',
            textAlign: TextAlign.center),
        actions: [
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(d, false),
                child: Text(TestiAdmin.t('annulla')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(d, true), child: Text(TestiAdmin.t('conferma')))),
          ]),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _invio = true);
    try {
      final esito = await Api.confermaFornitore(widget.spedizioneId, _servizioDi(c), c);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          content: Text('${TestiAdmin.t('confermata')}\n${TestiAdmin.t('awb')} ${esito['tracking_number'] ?? ''}',
              textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(d), child: Text(TestiAdmin.t('chiudi')))],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on ErroreApi catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.messaggio ?? TestiAdmin.t('errore_caricamento'))));
      }
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }

  String _servizioDi(Map<String, dynamic> c) => _card.firstWhere((x) => identical(x.$2, c)).$1;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barraApp(context, titolo: TestiAdmin.t('fornitori')),
        bottomNavigationBar: widget.generata || _card.isEmpty || !HomeStaff.puoGenerare
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: ElevatedButton(
                    onPressed: _scelta == null || _invio ? null : _conferma,
                    child: _invio
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(TestiAdmin.t('conferma')),
                  ),
                ),
              ),
        body: _attesa
            ? const Center(child: CircularProgressIndicator())
            : _errore != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_errore!, textAlign: TextAlign.center)))
                : _card.isEmpty
                    ? Center(
                        child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(TestiAdmin.t('nessuna_card_fornitori'), textAlign: TextAlign.center)))
                    : RefreshIndicator(
                        onRefresh: _carica,
                        child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
                          if (_salvateIl != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text('${TestiAdmin.t('calcolate_il')} ${Api.dataBreve(_salvateIl!)}',
                                  style: TextStyle(color: spedizioniTenue(context), fontSize: 13)),
                            ),
                          for (final sv in _servizi) ...[_riquadroServizio(sv), const SizedBox(height: 16)],
                        ]),
                      ),
      );

  /// Nota 510 V12: riquadro di un servizio, come il box del gestionale: nome col suo colore e
  /// prezzo di vendita in testa, le card dei fornitori dentro. Si apre e si chiude toccando la testa.
  Widget _riquadroServizio(_Servizio sv) {
    final aperto = _aperti.contains(sv.id);
    final proprio = _dellaSpedizione(sv);
    final tenue = spedizioniTenue(context);
    final testa = InkWell(
      onTap: () => setState(() => aperto ? _aperti.remove(sv.id) : _aperti.add(sv.id)),
      child: Row(children: [
        StrisciaServizio(colore: sv.colore, larghezza: 6, altezza: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sv.nome.isEmpty ? '-' : sv.nome,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.colori.testo)),
            Text(
                proprio
                    ? '${TestiAdmin.t('servizio_spedizione')} · ${_quanti(sv)}'
                    : _quanti(sv),
                style: TextStyle(fontSize: 12, color: proprio ? Stile.verdeTesto : tenue,
                    fontWeight: proprio ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
        Text(sv.vendita == null ? '' : _euro(sv.vendita),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Stile.verdeTesto)),
        const SizedBox(width: 4),
        Icon(aperto ? Icons.expand_less : Icons.expand_more, color: tenue),
      ]),
    );
    final riquadro = DecoratedBox(
      // il servizio della spedizione ha il bordo del suo colore, come il box scelto del gestionale
      decoration: BoxDecoration(
          borderRadius: Stile.angoli, border: Border.all(color: proprio ? sv.colore : Colors.transparent, width: 2)),
      child: SpedizioniCard(
        fascia: testa,
        child: aperto
            ? Column(children: [
                for (var i = 0; i < sv.card.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: tenue.withValues(alpha: 0.25)),
                  _rigaFornitore(sv.card[i]),
                ],
              ])
            : const SizedBox.shrink(),
      ),
    );
    // gli altri servizi un po' attenuati finche' sono chiusi, come i box del gestionale
    return Opacity(opacity: proprio || aperto ? 1 : 0.8, child: riquadro);
  }

  Widget _rigaFornitore(Map<String, dynamic> c) {
    final scelta = identical(c, _scelta);
    final tenue = spedizioniTenue(context);
    final logo = '${c['logo_url'] ?? ''}';
    final tempi = '${c['tempi'] ?? ''}'.trim();
    Widget cifra(String etichetta, dynamic valore, {bool forte = false}) =>
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(etichetta, style: TextStyle(fontSize: 11, color: tenue)),
          Text(valore == null ? '-' : _euro(valore),
              style: TextStyle(fontSize: forte ? 16 : 14, fontWeight: forte ? FontWeight.w700 : FontWeight.w500,
                  color: forte ? Stile.verdeTesto : context.colori.testo)),
        ]);
    return InkWell(
      onTap: widget.generata || !HomeStaff.puoGenerare ? null : () => setState(() => _scelta = c),
      child: Container(
        // la card scelta ha il bordo verde, come nel gestionale
        decoration: BoxDecoration(
            borderRadius: Stile.angoli,
            border: Border.all(color: scelta ? Stile.verde : Colors.transparent, width: 2),
            color: scelta ? Stile.verde.withValues(alpha: 0.08) : null),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (logo.startsWith('http') || logo.startsWith('/'))
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Image.network(logo.startsWith('/') ? Api.indirizzo(logo) : logo,
                  width: 44, height: 28, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 44)),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['corriere'] ?? c['vettore'] ?? ''}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.colori.testo)),
              if ('${c['servizio'] ?? ''}'.trim().isNotEmpty)
                Text('${c['servizio']}', style: TextStyle(fontSize: 12, color: tenue)),
              if (tempi.isNotEmpty) Text(tempi, style: TextStyle(fontSize: 12, color: tenue)),
              if (scelta)
                Text(TestiAdmin.t('scelta'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Stile.verdeTesto)),
            ]),
          ),
          cifra(TestiAdmin.t('acquisto'), c['prezzo']),
          const SizedBox(width: 14),
          cifra(TestiAdmin.t('vendita'), c['tariffa_vendita'], forte: true),
        ]),
      ),
    );
  }
}

/// Nota 510 V12: un servizio coi suoi fornitori (un box del gestionale)
class _Servizio {
  _Servizio({required this.id, required this.nome, required this.colore, required this.vendita, required this.card});

  final String id;
  final String nome;
  final Color colore;
  final dynamic vendita;
  final List<Map<String, dynamic>> card;
}
