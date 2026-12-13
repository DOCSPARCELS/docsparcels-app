import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../servizi/api.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import 'dettaglio_spedizione.dart';

/// Nota 392 V2: le notifiche del cliente, le stesse della campanella del sito.
/// Pallino verde sulle nuove; toccandone una diventa letta e, se e' di una spedizione, la apre.
class SchermataNotifiche extends StatefulWidget {
  const SchermataNotifiche({super.key});

  @override
  State<SchermataNotifiche> createState() => _SchermataNotificheState();
}

class _SchermataNotificheState extends State<SchermataNotifiche> {
  List<Map<String, dynamic>> _righe = [];
  bool _attesa = true;
  String? _errore;

  /// Nota 550: 50 alla volta, le successive scorrendo in fondo (prima solo le ultime 30)
  int _pagina = 1;
  int _pagine = 1;
  int _totale = 0;
  bool _altriAttesa = false;
  int _giro = 0;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final giro = ++_giro;
    setState(() {
      _altriAttesa = false;
      _attesa = _righe.isEmpty;
      _errore = null;
    });
    try {
      final r = await Api.notifiche(pagina: 1);
      Notifiche.mostraNumero((r['non_lette_recenti'] as num?)?.toInt() ?? 0);
      if (!mounted || giro != _giro) return;
      setState(() {
        _righe = ((r['notifiche'] as List?) ?? []).cast<Map<String, dynamic>>();
        _pagina = 1;
        _pagine = (r['pagine'] as num?)?.toInt() ?? 1;
        _totale = (r['totale'] as num?)?.toInt() ?? _righe.length;
      });
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = Testi.di(context).errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  Future<void> _altre() async {
    if (_attesa || _altriAttesa || _pagina >= _pagine) return;
    final giro = _giro;
    setState(() => _altriAttesa = true);
    try {
      final r = await Api.notifiche(pagina: _pagina + 1);
      if (!mounted || giro != _giro) return;
      final gia = _righe.map((n) => n['id']).toSet();
      setState(() {
        _righe = [
          ..._righe,
          ...((r['notifiche'] as List?) ?? []).cast<Map<String, dynamic>>().where((n) => !gia.contains(n['id'])),
        ];
        _pagina++;
        _pagine = (r['pagine'] as num?)?.toInt() ?? _pagina;
        _totale = (r['totale'] as num?)?.toInt() ?? _totale;
      });
    } on ErroreApi catch (_) {
      // resta l'elenco gia' caricato: si riprova scorrendo
    } finally {
      if (mounted && giro == _giro) setState(() => _altriAttesa = false);
    }
  }

  bool _letta(Map<String, dynamic> n) => n['letta'] == true || n['letta'] == 1;

  Future<void> _tutteLette() async {
    await Notifiche.segnaLette();
    await _carica();
  }

  Future<void> _apri(Map<String, dynamic> n) async {
    final id = (n['id'] as num?)?.toInt();
    if (!_letta(n) && id != null) {
      setState(() => n['letta'] = 1);
      await Notifiche.segnaLette(id: id);
    }
    final spedizione = (n['spedizione_id'] as num?)?.toInt();
    if (spedizione != null && '${n['url'] ?? ''}'.startsWith('/cliente/spedizione/') && mounted) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => SchermataDettaglioSpedizione(id: spedizione)));
    }
    if (!mounted) return;
    if (_pagina == 1) {
      _carica();
    } else {
      // Nota 550: elenco gia' scorso, non si riparte da capo: la spedizione aperta segna lette le sue
      setState(() {
        for (final r in _righe) {
          if (spedizione != null && r['spedizione_id'] == n['spedizione_id']) r['letta'] = 1;
        }
      });
    }
  }

  /// Il gestionale manda «24.11.2026 - 15:40»: qui «24.11.26 · 15:40»
  static String _data(String testo) {
    final m = RegExp(r'^(\d{2})\.(\d{2})\.\d{2}(\d{2}) - (\d{2}:\d{2})').firstMatch(testo);
    return m == null ? testo : '${m[1]}.${m[2]}.${m[3]} · ${m[4]}';
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final nuove = _righe.where((n) => !_letta(n)).length;
    return Scaffold(
      appBar: barraApp(context, titolo: t.t('notifiche')),
      body: SafeArea(
        child: _attesa
            ? const Center(child: CircularProgressIndicator())
            : _errore != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_errore!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        OutlinedButton(onPressed: _carica, child: Text(t.t('riprova'))),
                      ]),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _carica,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (s) {
                        if (s.metrics.pixels > s.metrics.maxScrollExtent - 300) _altre();
                        return false;
                      },
                      child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                      children: [
                        if (_righe.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                                t.t('x_di_y').replaceFirst('{x}', '${_righe.length}').replaceFirst('{y}', '$_totale'),
                                style: TextStyle(color: Stile.grigio, fontSize: 12)),
                          ),
                        if (nuove > 0)
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Stile.verdePulsanti,
                                foregroundColor: Colors.white,
                                shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                              ),
                              onPressed: _tutteLette,
                              icon: const Icon(Symbols.done_all, size: 20),
                              label: Text(t.t('segna_tutte_lette')),
                            ),
                          ),
                        if (nuove > 0) const SizedBox(height: 8),
                        if (_righe.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 60),
                            child: Center(
                                child: Text(t.t('nessuna_notifica'),
                                    style: TextStyle(color: context.colori.grigioLeggero))),
                          ),
                        for (final n in _righe) _riga(n),
                        if (_pagina < _pagine)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                                child:
                                    SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
                          ),
                      ],
                    ),
                    ),
                  ),
      ),
    );
  }

  Widget _riga(Map<String, dynamic> n) {
    final letta = _letta(n);
    final messaggio = '${n['messaggio'] ?? ''}'.trim();
    final rotta = '${n['rotta'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: context.colori.card,
        // Nota 434 V20: bordo sottile, nel tema scuro la scheda ha lo stesso grigio del fondo
        shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: context.colori.bordo)),
        child: InkWell(
          borderRadius: Stile.angoli,
          onTap: () => _apri(n),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // pallino verde sulle nuove
              Padding(
                padding: const EdgeInsets.only(top: 5, right: 10),
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: letta ? Colors.transparent : Stile.verde),
                ),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${n['titolo'] ?? ''}',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: letta ? FontWeight.w400 : FontWeight.w600,
                          color: context.colori.testo)),
                  // Nota 456: sotto il titolo mittente e destinatario della spedizione
                  if (rotta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(rotta, style: TextStyle(fontSize: 13, color: context.colori.grigioLeggero)),
                  ],
                  if (messaggio.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(messaggio, style: TextStyle(fontSize: 13, color: context.colori.grigioLeggero)),
                  ],
                  const SizedBox(height: 4),
                  Text(_data('${n['data_creazione'] ?? ''}'),
                      style: TextStyle(fontSize: 12, color: context.colori.grigioLeggero)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
