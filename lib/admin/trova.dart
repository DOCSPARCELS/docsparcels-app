import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../schermate/profilo.dart' show CardApp, SchermataProfiloState;
import '../servizi/api.dart';
import '../stile.dart';
import 'barra_staff.dart';
import 'testi_admin.dart';

/// Nota 510 V3: Trova, come la lente del gestionale (/api/trova_spedizione): MOS, AWB,
/// telefono, societa' o contatto, nel gestionale nuovo e nel vecchio. Una sola spedizione
/// si apre subito; piu' di una si mostrano in elenco, dalla piu' recente.
class SchermataTrova extends StatefulWidget {
  const SchermataTrova({super.key});

  @override
  State<SchermataTrova> createState() => _SchermataTrovaState();
}

class _SchermataTrovaState extends State<SchermataTrova> {
  final _testo = TextEditingController();
  bool _attesa = false;
  String? _messaggio;
  List<Map<String, dynamic>> _elenco = [];

  @override
  void dispose() {
    _testo.dispose();
    super.dispose();
  }

  Future<void> _cerca() async {
    final testo = _testo.text.trim();
    if (testo.isEmpty || _attesa) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _attesa = true;
      _messaggio = null;
      _elenco = [];
    });
    try {
      final r = await Api.trova(testo);
      if (!mounted) return;
      if (r['bozza_cliente'] is Map) {
        final b = (r['bozza_cliente'] as Map).cast<String, dynamic>();
        setState(() => _elenco = [
              {'id': b['mos'], 'db_source': 'BOZZA', 'mittente': '${b['cliente'] ?? ''}'}
            ]);
      } else if (r['spedizioni'] is List) {
        setState(() => _elenco = (r['spedizioni'] as List).cast<Map<String, dynamic>>());
      } else if (r['spedizione_id'] != null) {
        final riga = {'id': r['spedizione_id'], 'db_source': r['db_source']};
        setState(() => _elenco = [riga]);
        _apri(riga);
      }
    } on ErroreApi catch (e) {
      if (!mounted) return;
      setState(() => _messaggio = e.stato == 404
          ? TestiAdmin.t('nessun_risultato')
          : e.codice == 'rete'
              ? TestiAdmin.t('errore_rete')
              : (e.messaggio ?? TestiAdmin.t('errore_caricamento')));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  void _apri(Map<String, dynamic> riga) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => SchermataSpedizioneBreve(riga: riga)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: barraStaff(context, titolo: TestiAdmin.t('trova'), conTrova: false),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _testo,
              autofocus: true,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _cerca(),
              decoration: InputDecoration(
                hintText: TestiAdmin.t('trova_suggerimento'),
                prefixIcon: const Icon(Symbols.search),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Nota 510 V6: il tema da' ai pulsanti verdi la larghezza piena (Size.fromHeight): in una riga
          // la larghezza e' infinita, Flutter non riesce a disegnare e la pagina restava grigia
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(88, 48)),
            onPressed: _attesa ? null : _cerca,
            child: Text(TestiAdmin.t('cerca')),
          ),
        ]),
        const SizedBox(height: 16),
        if (_attesa) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (_messaggio != null) Padding(padding: const EdgeInsets.all(16), child: Text(_messaggio!, textAlign: TextAlign.center)),
        if (_elenco.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('${_elenco.length} ${TestiAdmin.t('spedizioni_trovate')}',
                style: TextStyle(fontWeight: FontWeight.w700, color: Stile.verdeTesto)),
          ),
        for (final riga in _elenco)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: _RigaTrovata(riga: riga, onTap: () => _apri(riga))),
      ]),
    );
  }
}

class _RigaTrovata extends StatelessWidget {
  const _RigaTrovata({required this.riga, required this.onTap});

  final Map<String, dynamic> riga;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final grigio = TextStyle(color: context.colori.grigioLeggero, fontSize: 12.5);
    final fonte = '${riga['db_source'] ?? ''}';
    String luogo(String lato) => [riga['${lato}_cap'], riga['${lato}_citta'], riga['${lato}_nazione']]
        .where((x) => x != null && '$x'.trim().isNotEmpty)
        .join(' ');
    final mittente = '${riga['mittente'] ?? ''}';
    final destinatario = '${riga['destinatario'] ?? ''}';
    return CardApp(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('MOS ${riga['id'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
          const Spacer(),
          if (fonte == 'VECCHIO') Text(TestiAdmin.t('gestionale_vecchio'), style: grigio),
          if (fonte == 'BOZZA') Text(TestiAdmin.t('bozza_cliente'), style: grigio),
          if ('${riga['data'] ?? ''}'.isNotEmpty) Text(' ${riga['data']}', style: grigio),
        ]),
        if (mittente.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(mittente, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (luogo('mitt').isNotEmpty) Text(luogo('mitt'), style: grigio),
        ],
        if (destinatario.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(children: [
            Icon(Symbols.arrow_downward, size: 14, color: Stile.verdeTesto),
            const SizedBox(width: 4),
            Expanded(child: Text(destinatario, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
          if (luogo('dest').isNotEmpty) Text(luogo('dest'), style: grigio),
        ],
      ]),
    );
  }
}

/// Dati principali di una spedizione trovata. Il dettaglio completo arriva al passo 2.
class SchermataSpedizioneBreve extends StatefulWidget {
  const SchermataSpedizioneBreve({super.key, required this.riga});

  /// Riga di Trova: id, db_source (NUOVO, VECCHIO o BOZZA) e, dall'elenco, mittente e destinatario
  final Map<String, dynamic> riga;

  @override
  State<SchermataSpedizioneBreve> createState() => _SchermataSpedizioneBreveState();
}

class _SchermataSpedizioneBreveState extends State<SchermataSpedizioneBreve> {
  Map<String, dynamic>? _sped;
  String? _errore;
  bool _attesa = false;

  bool get _nuovo => '${widget.riga['db_source']}' == 'NUOVO';

  @override
  void initState() {
    super.initState();
    if (_nuovo) _carica();
  }

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final s = await Api.spedizioneBreve((widget.riga['id'] as num).toInt());
      if (mounted) setState(() => _sped = s);
    } on ErroreApi catch (e) {
      if (mounted) {
        setState(() => _errore = e.codice == 'rete' ? TestiAdmin.t('errore_rete') : TestiAdmin.t('errore_caricamento'));
      }
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// gg/mm/aaaa del gestionale -> gg.mm.aa (regola delle date mostrate all'utente)
  static String data(Object? valore) {
    final testo = '${valore ?? ''}'.trim();
    final parti = testo.split('/');
    if (parti.length == 3 && parti[2].length == 4) return '${parti[0]}.${parti[1]}.${parti[2].substring(2)}';
    return testo;
  }

  static String _testo(Object? v) => v == null ? '' : '$v'.trim();

  static String _persona(Map<String, dynamic> s, String lato) {
    final nome = _testo(s['${lato}_societa']).isNotEmpty ? _testo(s['${lato}_societa']) : _testo(s['${lato}_contatto']);
    final luogo = [s['${lato}_cap'], s['${lato}_citta'], s['${lato}_nazione']]
        .map(_testo)
        .where((x) => x.isNotEmpty)
        .join(' ');
    return [nome, luogo].where((x) => x.isNotEmpty).join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final riga = widget.riga;
    final fonte = '${riga['db_source'] ?? ''}';
    return Scaffold(
      appBar: barraStaff(context, titolo: '${riga['id'] ?? ''}', prefisso: 'MOS'),
      body: _attesa
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (_errore != null) ...[
                Text(_errore!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Center(child: OutlinedButton(onPressed: _carica, child: Text(TestiAdmin.t('riprova')))),
              ] else if (_nuovo && _sped != null)
                _datiNuovo(_sped!)
              else
                _datiDaTrova(riga, fonte),
              const SizedBox(height: 16),
              Text(TestiAdmin.t('dettaglio_in_arrivo'),
                  textAlign: TextAlign.center, style: TextStyle(color: context.colori.grigioLeggero, fontSize: 12.5)),
            ]),
    );
  }

  Widget _datiNuovo(Map<String, dynamic> s) {
    final peso = num.tryParse(_testo(s['peso_tassato']));
    final totale = num.tryParse(_testo(s['totale']));
    return CardApp(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Riga(TestiAdmin.t('data'), data(s['data_spedizione'])),
        _Riga(TestiAdmin.t('stato'), _testo(s['last_position'])),
        _Riga(TestiAdmin.t('vettore'), _testo(s['vettore'])),
        _Riga(TestiAdmin.t('servizio'), _testo(s['servizio'])),
        _Riga(TestiAdmin.t('awb'), _testo(s['awb'])),
        _Riga(TestiAdmin.t('mittente'), _persona(s, 'mitt')),
        _Riga(TestiAdmin.t('destinatario'), _persona(s, 'dest')),
        _Riga(TestiAdmin.t('colli'), _testo(s['numero_colli'])),
        _Riga(TestiAdmin.t('peso_tassato'), peso == null ? '' : '${peso.toStringAsFixed(2).replaceAll('.', ',')} kg'),
        _Riga(TestiAdmin.t('totale'), totale == null ? '' : SchermataProfiloState.euro(totale, 'it')),
      ]),
    );
  }

  Widget _datiDaTrova(Map<String, dynamic> r, String fonte) {
    String luogo(String lato) => [r['${lato}_cap'], r['${lato}_citta'], r['${lato}_nazione']]
        .map(_testo)
        .where((x) => x.isNotEmpty)
        .join(' ');
    return CardApp(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (fonte == 'VECCHIO') _Riga('', TestiAdmin.t('gestionale_vecchio')),
        if (fonte == 'BOZZA') ...[
          _Riga(TestiAdmin.t('bozza_cliente'), _testo(r['mittente'])),
          _Riga('', TestiAdmin.t('bozza_testo')),
        ] else ...[
          _Riga(TestiAdmin.t('data'), _testo(r['data'])),
          _Riga(TestiAdmin.t('mittente'), [_testo(r['mittente']), luogo('mitt')].where((x) => x.isNotEmpty).join('\n')),
          _Riga(TestiAdmin.t('destinatario'),
              [_testo(r['destinatario']), luogo('dest')].where((x) => x.isNotEmpty).join('\n')),
        ],
      ]),
    );
  }
}

/// Etichetta grigia a sinistra e valore a destra; le righe senza valore non si mostrano.
class _Riga extends StatelessWidget {
  const _Riga(this.etichetta, this.valore);

  final String etichetta;
  final String valore;

  @override
  Widget build(BuildContext context) {
    if (valore.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (etichetta.isNotEmpty)
          SizedBox(
            width: 110,
            child: Text(etichetta, style: TextStyle(color: context.colori.grigioLeggero, fontSize: 13)),
          ),
        Expanded(child: Text(valore, style: const TextStyle(fontSize: 14))),
      ]),
    );
  }
}
