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
class SchermataFornitori extends StatefulWidget {
  const SchermataFornitori({super.key, required this.spedizioneId, required this.generata});

  final int spedizioneId;

  /// Spedizione gia' generata: le card si vedono, ma non si conferma piu'
  final bool generata;

  @override
  State<SchermataFornitori> createState() => _SchermataFornitoriState();
}

class _SchermataFornitoriState extends State<SchermataFornitori> {
  /// (id del servizio, card)
  List<(String, Map<String, dynamic>)> _card = [];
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
      final card = <(String, Map<String, dynamic>)>[
        for (final e in per.entries)
          for (final c in ((e.value as List?) ?? []).cast<Map<String, dynamic>>()) (e.key, c),
      ];
      // dal prezzo d'acquisto piu' basso, come nel gestionale
      card.sort((a, b) => _num(a.$2['prezzo']).compareTo(_num(b.$2['prezzo'])));
      if (!mounted) return;
      setState(() {
        _card = card;
        _salvateIl = r['salvate_il'] as String?;
        _scelta = card.where((c) => c.$2['scelta'] == true || c.$2['scelta'] == 1).firstOrNull?.$2;
      });
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? TestiAdmin.t('errore_caricamento'));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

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
                          for (final (_, c) in _card) ...[_cardFornitore(c), const SizedBox(height: 16)],
                        ]),
                      ),
      );

  Widget _cardFornitore(Map<String, dynamic> c) {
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
    return DecoratedBox(
      // la card scelta ha il bordo verde, come nel gestionale
      decoration: BoxDecoration(
          borderRadius: Stile.angoli, border: Border.all(color: scelta ? Stile.verde : Colors.transparent, width: 2)),
      child: SpedizioniCard(
        onTap: widget.generata || !HomeStaff.puoGenerare ? null : () => setState(() => _scelta = c),
        fascia: SpedizioniFascia(data: '${c['corriere'] ?? c['vettore'] ?? ''}', numero: scelta ? TestiAdmin.t('scelta') : null),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            if (logo.startsWith('http') || logo.startsWith('/'))
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Image.network(logo.startsWith('/') ? Api.indirizzo(logo) : logo,
                    width: 44, height: 28, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 44)),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SpedizioniServizio(
                  servizio: '${c['servizio'] ?? ''}',
                  vettore: '',
                  colore: StrisciaServizio.daTesto(c['servizio_colore']),
                  grassetto: true,
                ),
                if ('${c['servizio_interno'] ?? ''}'.isNotEmpty)
                  Text('${c['servizio_interno']}', style: TextStyle(fontSize: 12, color: tenue)),
                if (tempi.isNotEmpty) Text(tempi, style: TextStyle(fontSize: 12, color: tenue)),
              ]),
            ),
            cifra(TestiAdmin.t('acquisto'), c['prezzo']),
            const SizedBox(width: 14),
            cifra(TestiAdmin.t('vendita'), c['tariffa_vendita'], forte: true),
          ]),
        ),
      ),
    );
  }
}
