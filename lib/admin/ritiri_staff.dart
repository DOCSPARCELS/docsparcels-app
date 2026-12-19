import 'package:flutter/material.dart';

import '../schermate/dettaglio_spedizione.dart';
import '../schermate/prenota_ritiro.dart';
import '../schermate/scheda_ritiro.dart' show indirizzoRitiro, nomeVettore, righeRitiroPresso;
import '../servizi/api.dart';
import '../stile.dart';
import '../widget/barra.dart';
import '../widget/fatture_card.dart';
import '../widget/pulsanti.dart';
import '../widget/spedizioni_card.dart' show spedizioniColore, spedizioniMos;
import 'home_staff.dart' show esciStaff;
import 'per_cliente.dart';
import 'testi_admin.dart';

String _testo(dynamic v) => v == null ? '' : '$v'.trim();

String _cifra(num v) {
  final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
  return s.replaceAll('.', ',');
}

List<Map<String, dynamic>> _colliDi(Map<String, dynamic> r) =>
    ((r['colli'] as List?) ?? []).whereType<Map>().map((c) => c.cast<String, dynamic>()).toList();

num _pesoDi(List<Map<String, dynamic>> colli) => colli.fold<num>(0, (s, c) => s + ((c['peso'] as num?) ?? 0));

/// «Scatola · 2,5 kg · 30×20×10 cm»
String testoColloRitiro(Map<String, dynamic> c) {
  final misure = [c['lunghezza'], c['larghezza'], c['altezza']].whereType<num>().where((m) => m > 0).toList();
  final peso = (c['peso'] as num?) ?? 0;
  return [
    _testo(c['imballaggio']),
    if (peso > 0) '${_cifra(peso)} kg',
    if (misure.length == 3) '${misure.map(_cifra).join('×')} cm',
  ].where((x) => x.isNotEmpty).join(' · ');
}

/// Riga «Colli» della card: numero, tipo, peso e misure; coi colli diversi solo numero e peso totale
String testoColliRitiro(Map<String, dynamic> r) {
  final colli = _colliDi(r);
  if (colli.isEmpty) return '';
  final righe = colli.map(testoColloRitiro).toSet();
  final peso = _pesoDi(colli);
  return [
    '${colli.length}',
    if (righe.length == 1) righe.first else if (peso > 0) '${_cifra(peso)} kg',
  ].where((x) => x.isNotEmpty).join(' · ');
}

/// Stato del ritiro nell'angolo della card: arancione da prenotare, verde prenotato, grigio gli altri
class StatoRitiroStaff extends StatelessWidget {
  const StatoRitiroStaff(this.stato, {super.key});

  final String stato;

  @override
  Widget build(BuildContext context) {
    final (fondo, scritta) = switch (stato) {
      'Da prenotare' => (const Color(0xFFFFF3E0), const Color(0xFFE65100)),
      'Prenotato' || 'Partita' => (const Color(0xFFE8F5E9), const Color(0xFF2E7D32)),
      _ => (const Color(0xFFE3E5E8), const Color(0xFF5C5C5C)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fondo, borderRadius: Stile.angoli),
      child: Text(stato, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scritta)),
    );
  }
}

/// «Prenota»: chiede conferma, prenota come il pulsante del gestionale e mostra la risposta del corriere.
/// Ritorna il ritiro aggiornato, null se non e' stato prenotato.
Future<Map<String, dynamic>?> prenotaRitiroStaff(BuildContext context, Map<String, dynamic> r) async {
  Widget riga(BuildContext c, String no, String si) => Row(children: [
        Expanded(
          child: OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.pop(c, false),
              child: Text(no)),
        ),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(si))),
      ]);
  final vettore = _testo(r['vettore']);
  final si = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      content: Text(
          [
            TestiAdmin.t('prenota_domanda')
                .replaceAll('{n}', '${r['id']}')
                .replaceAll('{v}', nomeVettore(vettore))
                .replaceAll('{g}', _testo(r['giorno'])),
            if (vettore.toUpperCase() == 'UPS') TestiAdmin.t('ups_a_pagamento'),
          ].join('\n'),
          textAlign: TextAlign.center),
      actions: [riga(c, TestiAdmin.t('annulla'), TestiAdmin.t('prenota'))],
    ),
  );
  if (si != true || !context.mounted) return null;
  showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())));
  Map<String, dynamic>? fatto;
  String messaggio;
  try {
    fatto = await Api.prenotaRitiroStaff(r['id'] as int);
    messaggio = _testo(fatto['messaggio']);
  } on ErroreApi catch (e) {
    messaggio = e.messaggio ?? TestiAdmin.t(e.codice == 'rete' ? 'errore_rete' : 'errore_caricamento');
  }
  if (!context.mounted) return null;
  Navigator.of(context, rootNavigator: true).pop();
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      icon: fatto != null
          ? const Icon(Icons.check_circle, color: Stile.verde, size: 48)
          : const Icon(Icons.warning_amber_rounded, color: Stile.matita, size: 48),
      content: Text(messaggio, textAlign: TextAlign.center),
      actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: const Text('Ok'))],
    ),
  );
  return (fatto?['ritiro'] as Map?)?.cast<String, dynamic>();
}

/// Nota 645: la sezione Ritiri del gestionale per admin e operatori. Quattro filtri (Oggi, Domani,
/// Da prenotare, Tutti), «Nuovo ritiro» e le card dei ritiri con «Prenota».
class SchermataRitiriStaff extends StatefulWidget {
  const SchermataRitiriStaff({super.key});

  @override
  State<SchermataRitiriStaff> createState() => _SchermataRitiriStaffState();
}

class _SchermataRitiriStaffState extends State<SchermataRitiriStaff> {
  static const _filtri = ['oggi', 'domani', 'da_prenotare', 'tutti'];

  String _quando = 'oggi';
  final List<Map<String, dynamic>> _righe = [];
  List<String> _vettori = [];
  bool _puoPrenotare = false;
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
      final r = await Api.ritiriStaff(_quando, pagina: _pagina + 1);
      if (!mounted || giro != _giro) return;
      setState(() {
        final gia = _righe.map((x) => x['id']).toSet();
        _righe.addAll(((r['ritiri'] as List?) ?? []).cast<Map<String, dynamic>>().where((x) => !gia.contains(x['id'])));
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
        _puoPrenotare = r['puo_prenotare'] == true;
        _vettori = ((r['vettori'] as List?) ?? []).map((v) => '$v').toList();
      });
    } on ErroreApi catch (e) {
      if (!mounted || giro != _giro) return;
      if (e.codice == 'chiave_non_valida') {
        await esciStaff(context, conferma: false);
        return;
      }
      setState(() => _errore = e.messaggio ?? TestiAdmin.t(e.codice == 'rete' ? 'errore_rete' : 'errore_caricamento'));
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  void _filtra(String quando) {
    if (quando == _quando) return;
    _quando = quando;
    _ricarica();
  }

  Future<void> _nuovo() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SchermataSceltaCliente(
            titolo: TestiAdmin.t('nuovo_ritiro'),
            occasionale: true,
            poi: () => SchermataPrenotaRitiro(vettoriStaff: _vettori))));
    if (mounted) _ricarica();
  }

  Future<void> _prenota(Map<String, dynamic> r) async {
    final dopo = await prenotaRitiroStaff(context, r);
    if (dopo == null || !mounted) return;
    setState(() {
      final i = _righe.indexWhere((x) => x['id'] == r['id']);
      if (i < 0) return;
      // prenotato: non e' piu' fra quelli da prenotare
      if (_quando == 'da_prenotare' && dopo['stato'] != 'Da prenotare') {
        _righe.removeAt(i);
      } else {
        _righe[i] = dopo;
      }
    });
  }

  Future<void> _apri(Map<String, dynamic> r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataSchedaRitiroStaff(ritiro: r)));
    if (mounted) _ricarica();
  }

  Widget _filtro(String quando) {
    final scelto = quando == _quando;
    return Expanded(
      child: Semantics(
        button: true,
        selected: scelto,
        child: Material(
          color: scelto ? const Color(0xFF2E7D32) : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: Stile.verdeTesto)),
          child: InkWell(
            onTap: () => _filtra(quando),
            child: SizedBox(
              height: 38,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(TestiAdmin.t('ritiri_$quando'),
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600, color: scelto ? Colors.white : Stile.verdeTesto)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: barraApp(context, titolo: TestiAdmin.t('ritiri'), blu: true),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                for (final q in _filtri) ...[if (q != _filtri.first) const SizedBox(width: 8), _filtro(q)],
              ]),
            ),
            if (_puoPrenotare)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: PulsanteInRilievo(altezza: 48, onPressed: _nuovo, child: Text('+ ${TestiAdmin.t('nuovo_ritiro')}')),
              ),
            Expanded(child: _elenco()),
          ]),
        ),
      );

  Widget _elenco() {
    if (_errore != null && _righe.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_errore!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _ricarica, child: Text(TestiAdmin.t('riprova'))),
          ]),
        ),
      );
    }
    if (_righe.isEmpty) {
      return Center(
        child: _attesa
            ? const CircularProgressIndicator()
            : Text(TestiAdmin.t('nessun_ritiro_$_quando'), style: TextStyle(color: Stile.grigio)),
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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          itemCount: _righe.length + (_attesa ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: 16),
          itemBuilder: (_, i) => i < _righe.length
              ? CardRitiroStaff(ritiro: _righe[i], apri: () => _apri(_righe[i]), prenota: () => _prenota(_righe[i]))
              : const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator())),
        ),
      ),
    );
  }
}

/// Il corriere col quadratino del suo colore e, accanto, la fascia oraria o il numero di conferma
class _Corriere extends StatelessWidget {
  const _Corriere(this.r);

  final Map<String, dynamic> r;

  @override
  Widget build(BuildContext context) {
    final conferma = _testo(r['prenotazione']);
    final dopo = conferma.isNotEmpty ? 'conferma $conferma' : _testo(r['fascia']);
    return Row(children: [
      Container(
          width: 12,
          height: 8,
          decoration: BoxDecoration(
              color: spedizioniColore(r['colore_vettore']) ?? Stile.grigio, borderRadius: Stile.angoli)),
      const SizedBox(width: 6),
      Expanded(
        child: Text([nomeVettore(_testo(r['vettore'])), dopo].where((x) => x.isNotEmpty).join(' · '),
            style: TextStyle(fontSize: 13, height: 1.45, color: context.colori.testo)),
      ),
    ]);
  }
}

class CardRitiroStaff extends StatelessWidget {
  const CardRitiroStaff({super.key, required this.ritiro, required this.apri, required this.prenota});

  final Map<String, dynamic> ritiro;
  final VoidCallback apri;
  final VoidCallback prenota;

  @override
  Widget build(BuildContext context) {
    final r = ritiro;
    final testo = TextStyle(fontSize: 13, height: 1.45, color: context.colori.testo);
    final colli = testoColliRitiro(r);
    final codice = _testo(r['codice_cliente']);
    final giorno = _testo(r['giorno']);
    return CardConFascia(
      onTap: apri,
      sinistra: ['${TestiAdmin.t('ritiro')} ${r['id']}', giorno].where((x) => x.isNotEmpty).join(' · '),
      destra: StatoRitiroStaff(_testo(r['stato'])),
      corpo: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(
            TextSpan(children: [
              TextSpan(text: Api.nomeProprio(_testo(r['nome'])), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (codice.isNotEmpty) TextSpan(text: ' · $codice'),
            ]),
            style: testo),
        Text(indirizzoRitiro(r, unaRiga: true), style: testo),
        _Corriere(r),
        if (colli.isNotEmpty)
          Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '${TestiAdmin.t('colli')} ', style: TextStyle(fontSize: 11, color: ColoriCard.tenue(context))),
                TextSpan(text: colli),
              ]),
              style: testo),
        if (r['prenotabile'] == true)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PulsanteInRilievo(
                altezza: 36,
                larghezza: 104,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: prenota,
                child: Text(TestiAdmin.t('prenota'), style: const TextStyle(fontSize: 13)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Nota 645: scheda di un ritiro per lo staff, con colli, pesi e misure e «Prenota»
class SchermataSchedaRitiroStaff extends StatefulWidget {
  const SchermataSchedaRitiroStaff({super.key, required this.ritiro});

  final Map<String, dynamic> ritiro;

  @override
  State<SchermataSchedaRitiroStaff> createState() => _SchermataSchedaRitiroStaffState();
}

class _SchermataSchedaRitiroStaffState extends State<SchermataSchedaRitiroStaff> {
  late Map<String, dynamic> _r = widget.ritiro;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    try {
      final r = await Api.ritiroStaff(widget.ritiro['id'] as int);
      if (mounted && r.isNotEmpty) setState(() => _r = r);
    } on ErroreApi catch (_) {
      // restano i dati dell'elenco
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    final colli = _colliDi(r);
    final peso = _pesoDi(colli);
    final mos = r['spedizione_id'];
    Widget riga(String etichetta, dynamic valore) =>
        _testo(valore).isEmpty ? const SizedBox.shrink() : RigaCard(TestiAdmin.t(etichetta), _testo(valore));
    return Scaffold(
      appBar: barraApp(context, titolo: '${TestiAdmin.t('ritiro')} ${r['id']}', blu: true),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          CardConFascia(
            sinistra: _testo(r['giorno']),
            destra: StatoRitiroStaff(_testo(r['stato'])),
            corpo: EtichettaValore(TestiAdmin.t('ritiro_presso'), righeRitiroPresso(r), grassetto: true),
          ),
          const SizedBox(height: 16),
          RiquadroCard(
            child: Column(children: [
              riga('cliente', r['codice_cliente']),
              RigaCard(TestiAdmin.t('vettore'), nomeVettore(_testo(r['vettore'])),
                  inizio: Container(
                      width: 12,
                      height: 8,
                      margin: const EdgeInsets.only(top: 5),
                      decoration: BoxDecoration(
                          color: spedizioniColore(r['colore_vettore']) ?? Stile.grigio, borderRadius: Stile.angoli))),
              riga('conferma_numero', r['prenotazione']),
              riga('fascia_oraria', r['fascia']),
              riga('pronti_dalle', r['pronti_dalle']),
              riga('punto_ritiro', r['punto_ritiro']),
              riga('telefono', r['telefono']),
              riga('awb', r['awb']),
              riga('note', r['note']),
            ]),
          ),
          if (colli.isNotEmpty) ...[
            const SizedBox(height: 16),
            RiquadroCard(
              child: Column(children: [
                riga('colli', colli.length),
                if (peso > 0) riga('peso_totale', '${_cifra(peso)} kg'),
                for (var i = 0; i < colli.length; i++)
                  RigaCard('${TestiAdmin.t('collo')} ${i + 1}', testoColloRitiro(colli[i])),
              ]),
            ),
          ],
          if (mos is int) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataDettaglioSpedizione(id: mos))),
              child: Text('${TestiAdmin.t('spedizione')} ${spedizioniMos(mos)}'),
            ),
          ],
          if (r['prenotabile'] == true) ...[
            const SizedBox(height: 16),
            PulsanteInRilievo(
              onPressed: () async {
                final dopo = await prenotaRitiroStaff(context, r);
                if (dopo != null && mounted) setState(() => _r = dopo);
              },
              child: Text(TestiAdmin.t('prenota')),
            ),
          ],
        ]),
      ),
    );
  }
}
