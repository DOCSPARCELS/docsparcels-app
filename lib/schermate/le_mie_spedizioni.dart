import 'dart:async';

import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../widget/barra.dart';
import '../testi.dart';
import 'dettaglio_spedizione.dart';
import 'entrata.dart';
import 'nuova_spedizione.dart';
import 'pagamenti_fatture.dart';
import 'profilo.dart';
import '../widget/striscia_servizio.dart';
import '../widget/elimina_spedizione.dart';
import '../widget/spedizioni_card.dart';
import '../admin/barra_staff.dart';
import '../admin/filtri_spedizioni.dart';
import '../admin/per_cliente.dart';
import '../admin/testi_admin.dart';

/// Le mie spedizioni (nota 368): le stesse righe e gli stessi filtri dell'elenco del sito.
///
/// Nota 510 V9: lo stesso elenco serve allo staff (admin e operatori), con [modo]:
/// - spedizioni: tutte, dalla piu' recente, con i filtri della ricerca spedizioni del gestionale;
/// - daConfermare: richieste dal modulo e Incomplete, dalla piu' vecchia, con la provenienza;
/// - trova: la ricerca della lente del gestionale (MOS, AWB, telefono, societa') per [testo].
/// Per i clienti (modo cliente) non cambia niente.
enum ModoElenco { cliente, spedizioni, daConfermare, trova }

class SchermataLeMieSpedizioni extends StatefulWidget {
  const SchermataLeMieSpedizioni({super.key, this.modo = ModoElenco.cliente, this.testo = ''});

  final ModoElenco modo;

  /// Per Trova: il testo da cercare subito
  final String testo;

  @override
  State<SchermataLeMieSpedizioni> createState() => _SchermataLeMieSpedizioniState();
}

const _filtri = ['', 'transito', 'consegnate', 'bozze'];
const _arancio = Color(0xFFFF9800);

class _SchermataLeMieSpedizioniState extends State<SchermataLeMieSpedizioni> with SingleTickerProviderStateMixin {
  late final TabController _schede = TabController(length: _filtri.length, vsync: this);
  final _cerca = TextEditingController();
  Timer? _ritardo;

  /// Nota 434: periodo scelto (da giorno a giorno) e freccina «torna su»
  DateTimeRange? _periodo;
  final _scorrimento = ScrollController();
  bool _frecciaSu = false;

  final List<Map<String, dynamic>> _righe = [];
  int _pagina = 0;
  int _pagine = 1;
  int _totale = 0;
  bool _attesa = false;
  String? _errore;

  /// Ogni nuova ricerca annulla le risposte di quelle prima
  int _giro = 0;

  /// Nota 373 V5: nelle Bozze anche le spedizioni con una richiesta di pagamento aperta
  List<Map<String, dynamic>> _daPagare = [];

  /// Nota 406: testi del sito per conferma, richiesta inviata e richiesta in corso, nella lingua del cliente
  Map<String, dynamic> _testiElim = {};

  bool get _bozze => !_staff && _filtri[_schede.index] == 'bozze';

  bool get _staff => widget.modo != ModoElenco.cliente;

  /// Nota 510 V8: filtri della ricerca spedizioni del gestionale scelti (vettore, cliente, stato...)
  Map<String, String> _filtriStaff = {};

  /// Nota 623: Incomplete / Da confermare arrivano tutte insieme; ricerca, periodo e provenienza
  /// filtrano qui, e l'elenco resta visibile finche' non si scrive
  List<Map<String, dynamic>> _tutteDaConfermare = [];
  String? _provenienza;
  final _fuocoCerca = FocusNode();
  bool get _daConfermare => widget.modo == ModoElenco.daConfermare;

  List<Map<String, dynamic>> _filtraDaConfermare() {
    final cerca = _cerca.text.trim().toLowerCase();
    final soloCifre = cerca.replaceAll(RegExp(r'\s'), '');
    return _tutteDaConfermare.where((r) {
      if (_provenienza != null && '${r['provenienza'] ?? ''}' != _provenienza) return false;
      if (!_nelPeriodo('${r['data'] ?? ''}')) return false;
      if (cerca.isEmpty) return true;
      final campi = ['mos', 'id', 'mittente', 'mitt_citta', 'mitt_cap', 'destinatario', 'dest_citta', 'dest_cap',
          'servizio', 'vettore', 'awb', 'cliente', 'cliente_nome', 'data'];
      return campi.any((k) {
        final valore = '${r[k] ?? ''}'.toLowerCase();
        return valore.contains(cerca) || (soloCifre.isNotEmpty && valore.replaceAll(RegExp(r'\s'), '').contains(soloCifre));
      });
    }).toList();
  }

  void _rifiltraDaConfermare() {
    setState(() {
      _righe
        ..clear()
        ..addAll(_filtraDaConfermare());
      _totale = _righe.length;
    });
  }

  /// Nota 623: provenienza (dal sito, incompleta, bozza dell'app) al posto dei filtri del gestionale
  Future<void> _scegliProvenienza() async {
    final voci = <String?, String>{
      null: TestiAdmin.t('tutte'),
      for (final p in _tutteDaConfermare.map((r) => '${r['provenienza'] ?? ''}').where((p) => p.isNotEmpty).toSet())
        p: p,
    };
    final scelta = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(TestiAdmin.t('provenienza'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          for (final e in voci.entries)
            ListTile(
              title: Text(e.value),
              trailing: e.key == _provenienza ? const Icon(Icons.check, color: Stile.verde) : null,
              onTap: () => Navigator.pop(c, e.key ?? ''),
            ),
        ]),
      ),
    );
    if (scelta == null || !mounted) return;
    _provenienza = scelta.isEmpty ? null : scelta;
    _rifiltraDaConfermare();
  }

  @override
  void initState() {
    super.initState();
    _scorrimento.addListener(() {
      final mostra = _scorrimento.hasClients && _scorrimento.offset > 600;
      if (mostra != _frecciaSu) setState(() => _frecciaSu = mostra);
    });
    _schede.addListener(() {
      if (!_schede.indexIsChanging) _ricarica();
    });
    _cerca.text = widget.testo;
    _ricarica();
  }

  @override
  void dispose() {
    _ritardo?.cancel();
    _scorrimento.dispose();
    _schede.dispose();
    _cerca.dispose();
    _fuocoCerca.dispose();
    super.dispose();
  }

  Testi get _t => Testi.di(context);

  Future<void> _ricarica() async {
    _giro++;
    setState(() {
      _righe.clear();
      _pagina = 0;
      _pagine = 1;
      _totale = 0;
      _errore = null;
      _daPagare = [];
    });
    if (!_staff && (_bozze || _filtri[_schede.index] == '')) _caricaDaPagare(_giro);
    await _caricaAltre();
  }

  Future<void> _caricaDaPagare(int giro) async {
    try {
      final r = await Api.pagamentiAperti();
      if (!mounted || giro != _giro) return;
      final cerca = _cerca.text.trim().toLowerCase();
      setState(() => _daPagare = ((r['spedizioni'] as List?) ?? [])
          .cast<Map<String, dynamic>>()
          .where((s) => cerca.isEmpty ||
              ['id', 'destinatario', 'dest_citta'].any((k) => '${s[k] ?? ''}'.toLowerCase().contains(cerca)))
          // Nota 434 V6: anche il filtro per data
          .where((s) => _nelPeriodo('${s['data'] ?? ''}'))
          .map((s) => {
                ...s,
                'tipo': 'spedizione',
                'mos': s['id'],
                'data': Api.dataBreve('${s['data'] ?? ''}'),
                'totale': s['importo'],
                'da_pagare': true,
              })
          .toList());
    } on ErroreApi catch (_) {
      // l'elenco delle bozze resta comunque
    }
  }

  Future<void> _paga(Map<String, dynamic> s) async {
    final metodi = (((s['pagamento'] as Map?)?['metodi'] as List?) ?? ['carta', 'bonifico']).cast<String>();
    final cambiato = await pagaCon(context, metodi, (m) => Api.pagaSpedizione(s['id'] as int, m));
    if (cambiato && mounted) _ricarica();
  }

  /// Nota 434 V6: giro che sta caricando; due letture dello stesso giro davano righe doppie
  int? _giroInCorso;

  Future<void> _caricaAltre() async {
    if (_attesa && _giroInCorso == _giro) return;
    if (_pagina >= _pagine) return;
    final giro = _giro;
    _giroInCorso = giro;
    setState(() => _attesa = true);
    try {
      if (widget.modo == ModoElenco.trova) {
        await _caricaTrova(giro);
        return;
      }
      final r = await Api.leMieSpedizioni(
          stato: _staff ? '' : _filtri[_schede.index],
          cerca: _cerca.text.trim(),
          pagina: _pagina + 1,
          dataDa: _periodo == null ? null : _iso(_periodo!.start),
          dataA: _periodo == null ? null : _iso(_periodo!.end),
          filtriStaff: _filtriStaff,
          daConfermare: widget.modo == ModoElenco.daConfermare);
      if (!mounted || giro != _giro) return;
      if (_daConfermare) {
        _testiElim = (r['testi_eliminazione'] as Map<String, dynamic>?) ?? _testiElim;
        _tutteDaConfermare = ((r['spedizioni'] as List?) ?? []).cast<Map<String, dynamic>>();
        _pagina = 1;
        _pagine = 1;
        _rifiltraDaConfermare();
        return;
      }
      setState(() {
        _righe.addAll(((r['spedizioni'] as List?) ?? []).cast<Map<String, dynamic>>());
        _testiElim = (r['testi_eliminazione'] as Map<String, dynamic>?) ?? _testiElim;
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
        _totale = (r['totale'] as int?) ?? _righe.length;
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
      setState(() => _errore = e.messaggio ?? _t.errore(e.codice));
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  /// Nota 510 V9: Trova, come la lente del gestionale. Un solo risultato apre subito la scheda.
  Future<void> _caricaTrova(int giro) async {
    final testo = _cerca.text.trim();
    var righe = <Map<String, dynamic>>[];
    String? avviso;
    if (testo.isNotEmpty) {
      try {
        final r = await Api.trova(testo);
        String tipo(dynamic fonte) => '$fonte' == 'VECCHIO' ? 'vecchia' : '$fonte' == 'BOZZA' ? 'bozza_cliente' : 'spedizione';
        if (r['spedizione_id'] != null) {
          righe = [
            {'id': int.tryParse('${r['spedizione_id']}'), 'mos': r['spedizione_id'], 'tipo': tipo(r['db_source'])}
          ];
        } else if (r['bozza_cliente'] != null) {
          // Nota 656: «del cliente» solo se l'ha fatta davvero lui
          final ufficio = r['bozza_cliente'] is Map ? r['bozza_cliente']['ufficio'] : null;
          avviso = TestiAdmin.t(ufficio == null ? 'bozza_testo' : 'bozza_ufficio').replaceAll('{nome}', '$ufficio');
        } else {
          righe = [
            for (final x in ((r['spedizioni'] as List?) ?? []).cast<Map<String, dynamic>>())
              {...x, 'tipo': tipo(x['db_source'])}
          ];
        }
      } on ErroreApi catch (e) {
        if (e.stato != 404) rethrow;
      }
    }
    if (!mounted || giro != _giro) return;
    setState(() {
      _righe.addAll(righe);
      _pagina = 1;
      _pagine = 1;
      _totale = righe.length;
      _errore = avviso;
    });
    if (righe.length == 1 && righe.first['tipo'] != 'bozza_cliente') _apri(righe.first);
  }

  /// Nota 510 V8: i filtri della ricerca spedizioni del gestionale (Anno e Mese diventano il periodo)
  Future<void> _scegliFiltriStaff() async {
    final scelta = await FiltriSpedizioni.apri(context, _filtriStaff);
    if (scelta == null || !mounted) return;
    setState(() {
      _filtriStaff = scelta.filtri;
      if (scelta.periodo != null) _periodo = scelta.periodo;
    });
    _ricarica();
  }

  /// Nota 434 V6: data della spedizione (YYYY-MM-DD... o gg.mm.aa) dentro il periodo scelto
  bool _nelPeriodo(String data) {
    if (_periodo == null) return true;
    DateTime? giorno = DateTime.tryParse(data.length >= 10 ? data.substring(0, 10) : data);
    final parti = data.split('.');
    if (giorno == null && parti.length == 3) {
      final anno = int.tryParse(parti[2]);
      giorno = DateTime.tryParse(
          '${anno == null ? '' : (anno < 100 ? 2000 + anno : anno)}-${parti[1].padLeft(2, '0')}-${parti[0].padLeft(2, '0')}');
    }
    if (giorno == null) return true;
    return !giorno.isBefore(_periodo!.start) && !giorno.isAfter(_periodo!.end);
  }

  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// gg.mm.aa, come nel resto del programma
  static String _breve(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${(d.year % 100).toString().padLeft(2, '0')}';

  /// Nota 434: filtro per data, da giorno a giorno, insieme alla ricerca
  Future<void> _scegliPeriodo() async {
    final oggi = DateTime.now();
    final scelto = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime(oggi.year, oggi.month, oggi.day).add(const Duration(days: 60)),
      initialDateRange: _periodo,
      helpText: _t.t('filtro_data'),
      builder: (c, figlio) => Theme(
        data: Theme.of(c).copyWith(
          colorScheme: Theme.of(c).colorScheme.copyWith(primary: Stile.verde, onPrimary: Colors.white),
        ),
        child: figlio!,
      ),
    );
    if (scelto == null || !mounted) return;
    setState(() => _periodo = scelto);
    _ricarica();
  }

  void _togliPeriodo() {
    setState(() => _periodo = null);
    _ricarica();
  }

  void _tornaSu() {
    if (_scorrimento.hasClients) {
      _scorrimento.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    }
  }

  void _cercaCambiata(String _) {
    // Trova cerca solo con «Cerca» sulla tastiera, come la lente del gestionale
    if (widget.modo == ModoElenco.trova) return;
    // Nota 623: le incomplete si filtrano subito, senza rileggerle
    if (_daConfermare) {
      _rifiltraDaConfermare();
      return;
    }
    _ritardo?.cancel();
    _ritardo = Timer(const Duration(milliseconds: 500), _ricarica);
  }

  /// Nota 617 V3: c'e' un filtro, un periodo o una ricerca
  bool get _mostraConteggio =>
      _staff &&
      (widget.modo == ModoElenco.spedizioni || _daConfermare) &&
      _filtrato &&
      !_attesa &&
      _errore == null;

  bool get _filtrato =>
      _filtriStaff.isNotEmpty || _periodo != null || _cerca.text.trim().isNotEmpty || _provenienza != null;

  Future<void> _apri(Map<String, dynamic> r) async {
    final tipo = '${r['tipo']}';
    final id = r['id'] as int?;
    if (id == null) return;
    if (tipo == 'bozza') {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => SchermataNuovaSpedizione(bozzaId: id)));
      if (mounted) _ricarica();
      return;
    }
    if (_staff) {
      // Nota 617 V3: bozza salvata dallo staff con l'app: si riapre nella nuova spedizione, per
      // conto dello stesso cliente (o dell'occasionale), e si completa (Salva / Genera)
      if (tipo == 'bozza_staff') {
        final codice = '${r['cliente'] ?? ''}';
        final occasionale = codice.isEmpty || codice == SchermataSceltaCliente.codiceOccasionale;
        await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ConCliente(
                cliente: {
                  'codice': occasionale ? SchermataSceltaCliente.codiceOccasionale : codice,
                  'societa_op': occasionale ? TestiAdmin.t('occasionale') : '${r['cliente_nome'] ?? r['mittente'] ?? codice}',
                },
                // Nota 632: si apre il riepilogo, come l'incompleta (si tocca la sezione da correggere)
                child: SchermataNuovaSpedizione(bozzaId: id, riepilogo: true))));
        if (mounted) _ricarica();
        return;
      }
      // Nota 510 V9: lo staff apre la stessa scheda dei clienti (con i fornitori); la bozza del cliente no
      if (tipo == 'bozza_cliente') return;
      final cambiata = await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) =>
              SchermataDettaglioSpedizione(id: id, vecchia: tipo == 'vecchia', richiesta: tipo == 'richiesta')));
      if (cambiata == true && mounted) _ricarica();
      return;
    }
    if (tipo == 'da_completare') {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          content: Text(_t.t('da_completare_sul_sito'), textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('chiudi')))],
        ),
      );
      return;
    }
    final cambiata = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataDettaglioSpedizione(id: id, vecchia: tipo == 'vecchia')));
    if (cambiata == true && mounted) _ricarica();
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      // Nota 434: con migliaia di spedizioni, un tocco riporta in cima
      floatingActionButton: _frecciaSu
          ? FloatingActionButton.small(
              tooltip: t.t('torna_su'),
              backgroundColor: Stile.verdePulsanti,
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
              onPressed: _tornaSu,
              child: const Icon(Icons.keyboard_arrow_up),
            )
          : null,
      appBar: barraApp(
        context,
        titolo: switch (widget.modo) {
          ModoElenco.cliente => t.t('le_mie_spedizioni'),
          ModoElenco.spedizioni => TestiAdmin.t('spedizioni'),
          ModoElenco.daConfermare => TestiAdmin.t('da_confermare'),
          ModoElenco.trova => TestiAdmin.t('trova'),
        },
        // Nota 510 V3: la lente Trova in tutte le schermate dello staff
        // Nota 623: nelle incomplete la lente porta al campo di ricerca (l'elenco resta visibile)
        azioni: _daConfermare
            ? [
                IconButton(
                  tooltip: TestiAdmin.t('cerca'),
                  icon: const Icon(Icons.search),
                  onPressed: () => _fuocoCerca.requestFocus(),
                ),
              ]
            : _staff && widget.modo != ModoElenco.trova
                ? const [LenteTrova()]
                : null,
        sotto: _staff ? null : TabBar(
          controller: _schede,
          // nota 373 V23: quattro schede su tutta la larghezza
          labelPadding: const EdgeInsets.symmetric(horizontal: 3),
          indicatorColor: Stile.verde,
          labelColor: Stile.verde,
          unselectedLabelColor: Stile.grigio,
          tabs: [
            for (final chiave in ['filtro_tutte', 'filtro_transito', 'filtro_consegnate', 'filtro_bozze'])
              Tab(child: FittedBox(fit: BoxFit.scaleDown, child: Text(t.t(chiave)))),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                Expanded(child: TextField(
                controller: _cerca,
                focusNode: _fuocoCerca,
                autofocus: widget.modo == ModoElenco.trova && widget.testo.isEmpty,
                onChanged: _cercaCambiata,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _ricarica(),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: widget.modo == ModoElenco.trova
                      ? TestiAdmin.t('trova_suggerimento')
                      : _daConfermare
                          ? TestiAdmin.t('cerca_incomplete')
                          : t.t('cerca_spedizione'),
                  // nota 434 V50 V36: la scritta intera, anche su due righe (prima era tagliata)
                  hintMaxLines: 2,
                  hintStyle: TextStyle(fontSize: 13, color: Stile.grigio),
                  suffixIcon: _cerca.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _cerca.clear();
                            _ricarica();
                          },
                        ),
                ),
              )),
                // Nota 434: calendario accanto alla ricerca, verde quando c'e' un periodo
                if (widget.modo != ModoElenco.trova) IconButton(
                  tooltip: t.t('filtro_data'),
                  onPressed: _scegliPeriodo,
                  icon: Icon(Icons.date_range, color: _periodo == null ? Stile.grigio : Stile.verde),
                ),
                // Nota 510 V8: gli altri filtri della ricerca spedizioni del gestionale, verdi se scelti
                if (widget.modo == ModoElenco.spedizioni)
                  IconButton(
                    tooltip: TestiAdmin.t('filtri'),
                    onPressed: _scegliFiltriStaff,
                    icon: Icon(Icons.tune, color: _filtriStaff.isEmpty ? Stile.grigio : Stile.verde),
                  ),
                // Nota 623: nelle incomplete il filtro e' la provenienza
                if (_daConfermare)
                  IconButton(
                    tooltip: TestiAdmin.t('provenienza'),
                    onPressed: _scegliProvenienza,
                    icon: Icon(Icons.tune, color: _provenienza == null ? Stile.grigio : Stile.verde),
                  ),
              ]),
            ),
            // Nota 623: periodo a sinistra e, a destra sulla stessa riga, il numero dei risultati
            if (_periodo != null || _mostraConteggio)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(children: [
                  if (_periodo != null) InputChip(
                    shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                    side: const BorderSide(color: Stile.verde),
                    label: Text('${_breve(_periodo!.start)} – ${_breve(_periodo!.end)}',
                        style: TextStyle(color: Stile.verdeTesto)),
                    onPressed: _scegliPeriodo,
                    deleteIcon: const Icon(Icons.close, size: 18, color: Stile.verde),
                    deleteButtonTooltipMessage: t.t('togli_date'),
                    onDeleted: _togliPeriodo,
                  ),
                  const Spacer(),
                  // Nota 617 V3: con un filtro (o la ricerca) quante spedizioni risultano, come nel gestionale
                  if (_mostraConteggio)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                          _totale == 1
                              ? TestiAdmin.t('una_spedizione')
                              : TestiAdmin.t('n_spedizioni').replaceAll('{n}', TestiAdmin.migliaia(_totale)),
                          style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 14)),
                    ),
                ]),
              ),
            Expanded(child: _elenco(t)),
          ],
        ),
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
    // Nota 373 V6: una spedizione da pagare gia' in elenco prende li' il «Paga» (niente doppioni);
    // nelle Bozze quelle che mancano vanno in cima
    final daPagare = {for (final d in _daPagare) d['id']: d};
    final presenti = {for (final r in _righe) r['id']};
    final righe = [
      if (_bozze) ..._daPagare.where((d) => !presenti.contains(d['id'])),
      for (final r in _righe)
        daPagare.containsKey(r['id'])
            ? {
                ...r,
                'da_pagare': true,
                'pagamento': daPagare[r['id']]!['pagamento'],
                'scadenza_link': daPagare[r['id']]!['scadenza_link'],
              }
            : r,
    ];
    if (righe.isEmpty) {
      return _attesa
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _ricarica,
              child: ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(t.t('nessuna_spedizione'), textAlign: TextAlign.center,
                      style: TextStyle(color: Stile.grigio)),
                ),
              ]),
            );
    }
    final altre = _pagina < _pagine;
    return RefreshIndicator(
      onRefresh: _ricarica,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (altre && n.metrics.pixels > n.metrics.maxScrollExtent - 300) _caricaAltre();
          return false;
        },
        child: ListView.separated(
          controller: _scorrimento,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: righe.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 32), // nota 434 V50 V47 V4: come la home (era 24)
          itemBuilder: (_, i) {
            if (i == righe.length) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: _attesa
                      ? const CircularProgressIndicator()
                      : Text('${_righe.length} / $_totale', style: TextStyle(color: Stile.grigio, fontSize: 13)),
                ),
              );
            }
            return _scorrevole(t, righe[i]);
          },
        ),
      ),
    );
  }

  /// Nota 373 V17: colori dello stato piu' scuri nel tema chiaro (sul bianco erano troppo chiari)
  Color _scuro(Color c) => context.temaScuro ? c : (Color.lerp(c, Colors.black, 0.35) ?? c);

  /// Richieste inviate («In richiesta», nota 652) e spedizioni da pagare («In lavorazione», nota 373 V5), in arancio.
  /// Nota 390: le bozze mai inviate non sono «in lavorazione» ma «Bozza», in grigio.
  static bool _inLavorazione(Map<String, dynamic> r) => r['da_pagare'] == true || '${r['tipo']}' == 'richiesta';

  static bool _bozza(Map<String, dynamic> r) =>
      r['da_pagare'] != true && const {'bozza', 'da_completare'}.contains('${r['tipo']}');

  // ------------------------------------------------------------ eliminare scorrendo (nota 406)

  /// Scorrendo da destra a sinistra: bozza eliminata, spedizione generata con richiesta all'assistenza.
  /// Il server dice cosa si puo' fare (campo «elimina», stesse regole del sito); dove non si puo' la riga
  /// non scorre.
  Widget _scorrevole(Testi t, Map<String, dynamic> r) {
    final azione = r['da_pagare'] == true ? null : r['elimina'] as String?;
    if (azione == null) return _riga(t, r);
    return Dismissible(
      key: ValueKey('${r['tipo']}-${r['id']}'),
      direction: DismissDirection.endToStart,
      background: sfondoElimina(context),
      confirmDismiss: (_) => _elimina(t, r, azione),
      onDismissed: (_) => setState(() {
        _righe.remove(r);
        if (_totale > 0) _totale--;
      }),
      child: _riga(t, r),
    );
  }

  /// true = la riga sparisce (bozza eliminata); false = resta (richiesta inviata, annullato o errore).
  /// Nota 434 V4: conferma ed eliminazione sono le stesse della scheda e della home (elimina_spedizione.dart).
  Future<bool> _elimina(Testi t, Map<String, dynamic> r, String azione) async {
    // Nota 617 V3: la bozza dello staff si elimina col suo numero MOS (come nel gestionale)
    final numero = azione == 'staff_bozza' ? (int.tryParse('${r['mos'] ?? ''}') ?? r['id'] as int) : r['id'] as int;
    final esito = await eliminaSpedizione(context, numero, azione, _testiElim);
    if (esito == EsitoEliminazione.eliminata) return true;
    if (esito == EsitoEliminazione.richiestaInviata && mounted) {
      // La spedizione resta: non scorre piu' e lo stato e' «Richiesta eliminazione» (nota 652)
      setState(() => segnaRichiestaEliminazione(r));
    }
    return false;
  }

  /// Nota 434 V50 V35: card come card_le_mie_spedizioni.png. In alto data, MOS a gruppi e stato
  /// (colore del codice di tracking del gestionale, campo 'colore'); al centro Da e A; in basso
  /// servizio ▪ vettore e importo. Resta il «Paga».
  Widget _riga(Testi t, Map<String, dynamic> r) {
    final lavorazione = _inLavorazione(r);
    final bozza = _bozza(r);
    final totale = r['totale'] as num?;
    // Nota 510 V8: in Da confermare dello staff lo stato e' la provenienza (Dal modulo, Incompleta)
    final provenienza = r['provenienza'] as String?;
    // Nota 652: stessi stati del sito, «Richiesta eliminazione» e «In richiesta»; da pagare resta «In lavorazione»
    final eliminazione = r['eliminazione_richiesta'] == true;
    final stato = provenienza ?? (eliminazione
        ? statoRichiestaEliminazione(t, _testiElim)
        : lavorazione
            ? t.t('${r['tipo']}' == 'richiesta' ? 'in_richiesta' : 'in_lavorazione')
            : bozza
                ? t.t('stato_bozza')
                : '${r['stato'] ?? ''}'.trim());
    final coloreStato = (eliminazione || lavorazione || bozza || provenienza != null)
        ? _scuro(_arancio)
        : spedizioniColore(r['colore']) ?? (r['consegnata'] == true ? Stile.verdeTesto : spedizioniTenue(context));
    String pulito(dynamic v) => Api.nomeProprio(v == null ? '' : '$v'.trim());
    String dove(dynamic cap, dynamic citta, dynamic nazione) {
      final luogo = [cap == null ? '' : '$cap'.trim(), pulito(citta)].where((v) => v.isNotEmpty).join(' ');
      return [luogo, pulito(nazione)].where((v) => v.isNotEmpty).join(' · ');
    }

    final servizio = '${r['servizio'] ?? ''}'.trim();
    final vettore = '${r['vettore'] ?? ''}'.trim();
    return SpedizioniCard(
      onTap: () => _apri(r),
      fascia: SpedizioniFascia(
        data: '${r['data'] ?? ''}',
        numero: spedizioniMos(r['mos'] ?? r['id']),
      ),
      // Nota 434 V50 V40 V2: lo stato in fondo, nel colore del codice di tracciamento del gestionale
      piede: stato.isEmpty ? null : SpedizioniStato(stato: stato, colore: coloreStato),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: SpedizioniLato(
                etichetta: t.t('home_da'),
                nome: pulito(r['mittente']),
                righe: [dove(r['mitt_cap'], r['mitt_citta'], r['mitt_nazione'] ?? r['mitt_codice_nazione'])],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SpedizioniLato(
                etichetta: t.t('home_a'),
                nome: pulito(r['destinatario']),
                righe: [dove(r['dest_cap'], r['dest_citta'], r['dest_nazione'] ?? r['dest_codice_nazione'])],
              ),
            ),
          ]),
          // Nota 510 V26: il primo collo (imballaggio, peso, misure), * se ce ne sono altri
          if (spedizioniPrimoCollo(r, t.lingua) != null) ...[
            const SizedBox(height: 10),
            Text(spedizioniPrimoCollo(r, t.lingua)!, style: TextStyle(fontSize: 13, color: spedizioniTenue(context))),
          ],
          if (servizio.isNotEmpty || vettore.isNotEmpty || totale != null) ...[
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: SpedizioniServizio(
                  servizio: servizio,
                  vettore: vettore,
                  colore: StrisciaServizio.daTesto(r['colore_servizio']),
                ),
              ),
              if (totale != null)
                Text(SchermataProfiloState.euro(totale, t.lingua),
                    style: TextStyle(color: context.colori.testo, fontWeight: FontWeight.w700, fontSize: 15)),
            ]),
          ],
          if (r['da_pagare'] == true && r['pagamento'] != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              if (r['scadenza_link'] != null)
                Expanded(
                  child: Text('${t.t('paga_entro')} ${Api.dataBreve('${r['scadenza_link']}')}',
                      // nota 434 V6: arancio piu' scuro nel tema chiaro, sul bianco si leggeva poco
                      style: TextStyle(color: context.temaScuro ? _arancio : const Color(0xFFB36A00), fontSize: 13)),
                )
              else
                const Spacer(),
              SizedBox(
                height: 36,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(90, 36)),
                  onPressed: () => _paga(r),
                  child: Text(t.t('paga')),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
