import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../schermate/dettaglio_spedizione.dart';
import '../servizi/api.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import 'testi_admin.dart';

/// Nota 638: la campanella dell'admin, con le stesse notifiche delle campanelle del gestionale
/// (Spedizioni, Autogenerate, Pagamenti...). «Letta» e' condiviso col gestionale: segnata qui, e' letta
/// anche li'. Toccandone una diventa letta e apre la spedizione o la richiesta, se c'e'.
class SchermataNotificheStaff extends StatefulWidget {
  const SchermataNotificheStaff({super.key});

  @override
  State<SchermataNotificheStaff> createState() => _SchermataNotificheStaffState();
}

class _SchermataNotificheStaffState extends State<SchermataNotificheStaff> {
  List<Map<String, dynamic>> _righe = [];
  List<Map<String, dynamic>> _gruppi = [];
  String? _gruppo;
  int _nonLette = 0;
  int _pagina = 1;
  int _pagine = 1;
  bool _attesa = true;
  bool _altriAttesa = false;
  String? _errore;
  int _giro = 0;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  static List<Map<String, dynamic>> _elenco(dynamic v) => ((v as List?) ?? []).cast<Map<String, dynamic>>();

  Future<void> _carica() async {
    final giro = ++_giro;
    setState(() {
      _altriAttesa = false;
      _attesa = _righe.isEmpty;
      _errore = null;
    });
    try {
      final r = await Api.adminNotifiche(gruppo: _gruppo);
      if (!mounted || giro != _giro) return;
      setState(() {
        _righe = _elenco(r['notifiche']);
        _gruppi = _elenco(r['gruppi']);
        _nonLette = (r['non_lette'] as num?)?.toInt() ?? 0;
        _pagina = 1;
        _pagine = (r['pagine'] as num?)?.toInt() ?? 1;
      });
      Notifiche.mostraNumero(_nonLette);
    } on ErroreApi catch (e) {
      if (mounted && giro == _giro) setState(() => _errore = Testi.di(context).errore(e.codice));
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  Future<void> _altre() async {
    if (_attesa || _altriAttesa || _pagina >= _pagine) return;
    final giro = _giro;
    setState(() => _altriAttesa = true);
    try {
      final r = await Api.adminNotifiche(pagina: _pagina + 1, gruppo: _gruppo);
      if (!mounted || giro != _giro) return;
      String chiave(Map<String, dynamic> n) => '${n['tipo']}_${n['spedizione_id']}';
      final gia = _righe.map(chiave).toSet();
      setState(() {
        _righe = [..._righe, ..._elenco(r['notifiche']).where((n) => !gia.contains(chiave(n)))];
        _pagina++;
        _pagine = (r['pagine'] as num?)?.toInt() ?? _pagina;
      });
    } on ErroreApi catch (_) {
      // resta l'elenco gia' caricato: si riprova scorrendo
    } finally {
      if (mounted && giro == _giro) setState(() => _altriAttesa = false);
    }
  }

  void _scegliGruppo(String? gruppo) {
    if (gruppo == _gruppo) return;
    setState(() {
      _gruppo = gruppo;
      _righe = [];
    });
    _carica();
  }

  Future<void> _tutteLette() async {
    try {
      await Api.adminNotificheLette(gruppo: _gruppo);
    } on ErroreApi catch (_) {
      // l'elenco riletto dice com'e' rimasto
    }
    await _carica();
  }

  Future<void> _apri(Map<String, dynamic> n) async {
    if (n['letta'] != true) {
      setState(() {
        n['letta'] = true;
        if (_nonLette > 0) _nonLette--;
        for (final g in _gruppi) {
          if (g['gruppo'] == n['gruppo']) g['non_lette'] = ((g['non_lette'] as num?) ?? 1) - 1;
        }
      });
      Notifiche.mostraNumero(_nonLette);
      Api.adminNotificheLette(tipo: '${n['tipo']}', spedizioneId: (n['spedizione_id'] as num).toInt())
          .catchError((_) {});
    }
    final apre = n['apre'] as Map?;
    if (apre == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(TestiAdmin.t('notifica_solo_gestionale'), textAlign: TextAlign.center)));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SchermataDettaglioSpedizione(
            id: (apre['id'] as num).toInt(),
            vecchia: apre['tipo'] == 'vecchia',
            richiesta: apre['tipo'] == 'richiesta')));
  }

  /// «2026-12-19 11:51:33» -> «19.12.26 · 11:51»
  static String _data(String testo) {
    final m = RegExp(r'^\d{2}(\d{2})-(\d{2})-(\d{2})[ T](\d{2}:\d{2})').firstMatch(testo);
    return m == null ? testo : '${m[3]}.${m[2]}.${m[1]} · ${m[4]}';
  }

  int _nuoveDi(String? gruppo) => gruppo == null
      ? _nonLette
      : (_gruppi.firstWhere((g) => g['gruppo'] == gruppo, orElse: () => const {})['non_lette'] as num?)?.toInt() ?? 0;

  Widget _filtro(String? gruppo) {
    final nuove = _nuoveDi(gruppo);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        showCheckmark: false,
        selected: _gruppo == gruppo,
        onSelected: (_) => _scegliGruppo(gruppo),
        label: Text('${TestiAdmin.t('gruppo_${gruppo ?? 'tutte'}')}${nuove > 0 ? ' ($nuove)' : ''}',
            style: TextStyle(fontSize: 13, color: context.colori.testo)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      appBar: barraApp(context, titolo: TestiAdmin.t('notifiche')),
      body: SafeArea(
        child: Column(children: [
          if (_gruppi.isNotEmpty)
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 0),
                children: [_filtro(null), for (final g in _gruppi) _filtro('${g['gruppo']}')],
              ),
            ),
          Expanded(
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
                              if (_nuoveDi(_gruppo) > 0)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Align(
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
                                ),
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
                                      child: SizedBox(
                                          width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
                                ),
                            ],
                          ),
                        ),
                      ),
          ),
        ]),
      ),
    );
  }

  /// Come le righe delle notifiche dei clienti: pallino verde sulle non lette
  Widget _riga(Map<String, dynamic> n) {
    final letta = n['letta'] == true;
    final descrizione = '${n['descrizione'] ?? ''}'.trim();
    final leggero = context.colori.grigioLeggero;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: context.colori.card,
        shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: context.colori.bordo)),
        child: InkWell(
          borderRadius: Stile.angoli,
          onTap: () => _apri(n),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 5, right: 10),
                child: Container(
                  width: 9,
                  height: 9,
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: letta ? Colors.transparent : Stile.verde),
                ),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${n['titolo'] ?? ''}',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: letta ? FontWeight.w400 : FontWeight.w600,
                          color: context.colori.testo)),
                  if (descrizione.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(descrizione, style: TextStyle(fontSize: 13, color: leggero)),
                  ],
                  const SizedBox(height: 4),
                  Text('${_data('${n['data'] ?? ''}')} · ${TestiAdmin.t('gruppo_${n['gruppo']}')}',
                      style: TextStyle(fontSize: 12, color: leggero)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
