import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/fatture_card.dart';
import '../widget/pulsanti.dart';
import 'entrata.dart';
import 'prenota_ritiro.dart';
import 'scheda_ritiro.dart';

/// Ritiri del cliente (nota 373 V23): gli stessi della pagina «Ritiri» del sito, con giorno,
/// corriere, indirizzo, stato e numero di prenotazione. In fondo il pulsante per un ritiro nuovo.
class SchermataRitiri extends StatefulWidget {
  const SchermataRitiri({super.key});

  @override
  State<SchermataRitiri> createState() => _SchermataRitiriState();
}

class _SchermataRitiriState extends State<SchermataRitiri> {
  final List<Map<String, dynamic>> _righe = [];
  int _pagina = 0;
  int _pagine = 1;
  bool _attesa = false;
  String? _errore;

  /// Ogni rilettura annulla le risposte di quelle prima
  int _giro = 0;

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  Future<void> _ricarica() async {
    _giro++;
    setState(() {
      _righe.clear();
      _pagina = 0;
      _pagine = 1;
      _attesa = false;
      _errore = null;
    });
    await _altri();
  }

  Future<void> _altri() async {
    if (_attesa || _pagina >= _pagine) return;
    final giro = _giro;
    setState(() => _attesa = true);
    try {
      final r = await Api.ritiri(pagina: _pagina + 1);
      if (!mounted || giro != _giro) return;
      setState(() {
        _righe.addAll(((r['ritiri'] as List?) ?? []).cast<Map<String, dynamic>>());
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
      });
    } on ErroreApi catch (e) {
      if (!mounted || giro != _giro) return;
      if (e.codice == 'chiave_non_valida') {
        await Api.esci();
        if (!mounted) return;
        Navigator.of(context)
            .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
        return;
      }
      setState(() => _errore = e.messaggio ?? Testi.di(context).errore(e.codice));
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  Future<void> _nuovo() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SchermataPrenotaRitiro()));
    if (mounted) _ricarica();
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      appBar: barraApp(context, titolo: t.t('ritiri')),
      body: SafeArea(
        // nota 434 V29: in alto si prenota, sotto l'elenco dei ritiri non ancora partiti
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            // nota 434 V50 V36 V2: verde pieno in rilievo
            child: PulsanteInRilievo(
              altezza: 52,
              onPressed: _nuovo,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.add_circle_outline),
                const SizedBox(width: 8),
                Flexible(child: Text(t.t('prenota_nuovo_ritiro'), style: const TextStyle(fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(t.t('i_tuoi_ritiri'),
                  style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600, fontSize: 15)),
            ),
          ),
          Expanded(child: _elenco(t)),
        ]),
      ),
    );
  }

  Widget _elenco(Testi t) {
    if (_errore != null && _righe.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_errore!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _ricarica, child: Text(t.t('riprova'))),
          ]),
        ),
      );
    }
    if (_righe.isEmpty) {
      return Center(
        child: _attesa
            ? const CircularProgressIndicator()
            : Text(t.t('nessun_ritiro'), style: TextStyle(color: Stile.grigio)),
      );
    }
    return RefreshIndicator(
      onRefresh: _ricarica,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _altri();
          return false;
        },
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          itemCount: _righe.length + (_attesa ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: 24), // nota 434 V50 V35
          itemBuilder: (_, i) => i < _righe.length
              ? _riga(t, i)
              : const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
        ),
      ),
    );
  }

  static String _testo(dynamic v) => v == null ? '' : '$v'.trim();

  /// Nota 373 V29: la scheda
  void _apri(Map<String, dynamic> r) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataSchedaRitiro(ritiro: r)));
  }

  /// Nota 434 V50 V35 (card_i_miei_ritiri_V2): in alto giorno, numero di prenotazione e stato;
  /// al centro «Ritiro presso» con l'indirizzo su una riga; in basso il vettore. Niente orari.
  /// Si apre toccando la card.
  Widget _riga(Testi t, int indice) {
    final r = _righe[indice];
    // Nota 460: nome in prima riga, poi «via · CAP città Italia»
    final luogo = righeRitiroPresso(r, unaRiga: true);
    final vettore = nomeVettore(_testo(r['vettore']));
    return CardConFascia(
      onTap: () => _apri(r),
      sinistra: _testo(r['giorno']),
      centro: _testo(r['prenotazione']),
      destra: StatoCard(testoStatoRitiro(t, r), colore: coloreStatoRitiro(context, r)),
      corpo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        EtichettaValore(t.t('ritiri_presso'), luogo),
        if (vettore.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(vettore, style: TextStyle(fontSize: 13, color: context.colori.testo)),
        ],
      ]),
    );
  }
}
