import 'package:flutter/material.dart';

import '../schermate/profilo.dart' show SchermataProfiloState;
import '../servizi/api.dart';
import '../stile.dart';
import '../widget/barra.dart';
import '../widget/servizio_card.dart';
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
/// piu' basso (renderTariffeCompatte). Il servizio della spedizione e' segnato.
/// Nota 510 V13: all'inizio tutti i servizi chiusi; si aprono e si chiudono con un tocco.
class SchermataFornitori extends StatefulWidget {
  const SchermataFornitori(
      {super.key, required this.spedizioneId, required this.generata, this.servizio, this.fiscali = const {}});

  final int spedizioneId;

  /// Nota 510 V17: carburante e IVA del pagante (staff.fiscali del dettaglio), per lo scorporo
  final Map<String, dynamic> fiscali;

  /// Nome del servizio della spedizione (quello del gestionale), per segnarne il riquadro
  final String? servizio;

  /// Spedizione gia' generata: le card si vedono, ma non si conferma piu'
  final bool generata;

  @override
  State<SchermataFornitori> createState() => _SchermataFornitoriState();
}

class _SchermataFornitoriState extends State<SchermataFornitori> {
  /// (id del servizio, card)
  List<(String, Map<String, dynamic>)> _card = [];

  Map<String, dynamic> _perServizio = {};

  /// Nota 530: i servizi del cliente col totale di vendita del box (null = non letti, come prima)
  List<Map<String, dynamic>>? _serviziCliente;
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
      final servizi = Api.serviziSpedizioneStaff(widget.spedizioneId)
          .then<List<Map<String, dynamic>>?>((v) => v)
          .catchError((_) => null);
      final r = await Api.quotazioniFornitori(widget.spedizioneId);
      final serviziCliente = await servizi;
      final per = ((r['tariffe_per_servizio'] as Map?) ?? {}).cast<String, dynamic>();
      final card = <(String, Map<String, dynamic>)>[
        for (final e in per.entries)
          for (final c in ((e.value as List?) ?? []).cast<Map<String, dynamic>>()) (e.key, c),
      ];
      if (!mounted) return;
      setState(() {
        _perServizio = per;
        _serviziCliente = serviziCliente;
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
                          ElencoServiziFornitori(
                            perServizio: _perServizio,
                            servizi: _serviziCliente,
                            servizioProprio: widget.servizio,
                            scelta: _scelta,
                            // Nota 510 V17: si sceglie e si toglie sempre (la vendita del box segue);
                            // Conferma resta solo se la spedizione non e' generata e c'e' il permesso
                            onScegli: (c) => setState(() => _scelta = c),
                            fattore: ElencoServiziFornitori.fattoreFiscale(widget.fiscali),
                          ),
                        ]),
                      ),
      );
}

/// Nota 510 V12/V13: i servizi coi loro fornitori, come i box del gestionale. Lo usano la schermata
/// Fornitori (Da confermare, Spedizioni, Trova) e il Preventivo dello staff.
/// - Servizi dal prezzo di vendita piu' basso (renderizzaBoxServizi), card dal prezzo d'acquisto
///   piu' basso (renderTariffeCompatte), nome e colore dalla tabella servizi del gestionale.
/// - All'inizio tutti chiusi: una riga per servizio col nome, quanti fornitori e la vendita (quella
///   della card scelta, se c'e', altrimenti la piu' bassa). Un tocco apre, un altro chiude.
/// - Piu' servizi possono restare aperti insieme: sul telefono si confrontano senza riaprire.
class ElencoServiziFornitori extends StatefulWidget {
  const ElencoServiziFornitori(
      {super.key,
      required this.perServizio,
      this.servizioProprio,
      this.scelta,
      this.onScegli,
      this.nomi = const {},
      this.fattore = 1,
      this.tuttiIServizi = false,
      this.attesa = false,
      this.servizi,
      this.piede});

  /// Nota 530: i servizi del cliente della spedizione (GET /app/api/admin/spedizione/<id>/servizi),
  /// come i box del gestionale: solo questi, nel loro ordine, col totale di vendita; un servizio
  /// senza fornitori resta solo se e' quello della spedizione (_applicaRegolaBoxConFornitori)
  final List<Map<String, dynamic>>? servizi;

  /// Nota 510 V19 (Preventivo dello staff): anche i servizi di [nomi] senza card, perche' l'elenco
  /// e' l'unico elenco delle tariffe; [attesa]: le card dei fornitori stanno arrivando
  final bool tuttiIServizi;
  final bool attesa;

  /// Nota 510 V19: in fondo al box aperto (es. «Spedisci»), con la card scelta del servizio
  final Widget Function(String servizioId, Map<String, dynamic>? scelta)? piede;

  /// Nota 510 V17: (1 + carburante%) x (1 + IVA%) come _parametriFiscaliCorrenti del gestionale.
  /// La vendita del box nel dettaglio e' netta: la differenza (lorda) si scorpora con questo.
  /// Nel Preventivo il box mostra il totale, quindi 1.
  final num fattore;

  static num fattoreFiscale(Map<String, dynamic> f) {
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    var fattore = 1 + n(f['perc_carburante']) / 100;
    final aliquota = f['aliquota_iva'] == null ? 22 : n(f['aliquota_iva']);
    if (f['imponibilita'] == 'I' && aliquota > 0) fattore = fattore * (1 + aliquota / 100);
    return fattore;
  }

  /// tariffe_per_servizio del gestionale: id del servizio -> card
  final Map<String, dynamic> perServizio;

  /// Nome del servizio della spedizione: il suo riquadro e' segnato
  final String? servizioProprio;
  final Map<String, dynamic>? scelta;

  /// Card scelta o tolta (null). Senza, la scelta resta dentro l'elenco (Preventivo)
  final void Function(Map<String, dynamic>?)? onScegli;

  /// id -> (nome, colore, vendita) del servizio quando le card non li portano (Preventivo)
  final Map<String, Map<String, dynamic>> nomi;

  @override
  State<ElencoServiziFornitori> createState() => _ElencoServiziFornitoriState();
}

class _ElencoServiziFornitoriState extends State<ElencoServiziFornitori> {
  final Set<String> _aperti = {};

  /// Nota 510 V24: card col «Dettaglio costi» aperto
  final Set<Map<String, dynamic>> _costiAperti = Set.identity();

  /// scelta locale quando il genitore non la tiene (Preventivo)
  Map<String, dynamic>? _locale;

  Map<String, dynamic>? get _scelta => widget.onScegli != null ? widget.scelta : _locale;

  /// Un tocco sceglie la card, un secondo tocco la toglie
  void _tocca(Map<String, dynamic> c) {
    final nuova = identical(c, _scelta) ? null : c;
    if (widget.onScegli != null) {
      widget.onScegli!(nuova);
    } else {
      setState(() => _locale = nuova);
    }
  }

  /// Vendita del box: quella del servizio piu' la differenza della card scelta rispetto alla piu'
  /// economica (calcolaRicaricoFornitore del gestionale), scorporata di carburante e IVA
  num? _venditaBox(_Servizio sv) {
    if (sv.vendita == null) return null;
    // Nota 530: totali del gestionale (IVA compresa): la card salvata vale il totale del box,
    // un'altra card il totale da listino piu' la differenza lorda sulla piu' economica
    if (sv.listino != null) {
      final scelta = sv.card.where((c) => identical(c, _scelta)).firstOrNull;
      if (scelta == null || scelta['scelta'] == true || scelta['scelta'] == 1) return _num(sv.vendita);
      final costoMin = _num(sv.card.first['prezzo']);
      final costo = _num(scelta['prezzo']);
      final lordo = costo > costoMin ? ((costo - costoMin) * 100).round() / 100 : 0;
      return ((_num(sv.listino) + lordo) * 100).round() / 100;
    }
    final base = _num(sv.vendita);
    final scelta = sv.card.where((c) => identical(c, _scelta)).firstOrNull;
    if (scelta == null) return base;
    final costoMin = _num(sv.card.first['prezzo']);
    final costo = _num(scelta['prezzo']);
    final lordo = costo > costoMin ? ((costo - costoMin) * 100).round() / 100 : 0;
    final netto = widget.fattore > 0 ? lordo / widget.fattore : lordo;
    return ((base + netto) * 100).round() / 100;
  }

  static num _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

  String _euro(dynamic v) => SchermataProfiloState.euro(_num(v), 'it');

  List<_Servizio> get _servizi {
    final servizi = <_Servizio>[];
    if (widget.servizi != null) {
      for (final s in widget.servizi!) {
        final id = '${s['id']}';
        final card = ((widget.perServizio[id] as List?) ?? []).cast<Map<String, dynamic>>().toList();
        if (card.isEmpty && s['scelto'] != true) continue;
        card.sort((a, b) => _num(a['prezzo']).compareTo(_num(b['prezzo'])));
        servizi.add(_Servizio(
          id: id,
          nome: '${s['nome'] ?? ''}'.trim(),
          colore: StrisciaServizio.daTesto(s['colore']),
          vendita: s['totale'],
          listino: s['totale_listino'] ?? s['totale'],
          ivaInclusa: s['iva_inclusa'] == true,
          card: card,
        ));
      }
      return servizi;
    }
    // Nota 510 V19: nel Preventivo i servizi sono quelli calcolati ([nomi]), con o senza card
    final ids = widget.tuttiIServizi ? widget.nomi.keys.toList() : widget.perServizio.keys.toList();
    for (final id in ids) {
      final card = ((widget.perServizio[id] as List?) ?? []).cast<Map<String, dynamic>>().toList();
      if (card.isEmpty && !widget.tuttiIServizi) continue;
      // dentro il riquadro: dal prezzo d'acquisto piu' basso, come nel gestionale
      card.sort((a, b) => _num(a['prezzo']).compareTo(_num(b['prezzo'])));
      final primo = card.firstOrNull ?? const <String, dynamic>{};
      final altro = widget.nomi[id] ?? const {};
      final vendite = card.map((c) => c['tariffa_vendita']).where((v) => v != null && _num(v) > 0).toList();
      // Nota 530: nel Preventivo il box mostra il totale di vendita del servizio (come il
      // gestionale), non la tariffa base delle card
      final minima = altro['vendita'] != null && _num(altro['vendita']) > 0
          ? altro['vendita']
          : vendite.isEmpty
              ? null
              : vendite.reduce((a, b) => _num(a) <= _num(b) ? a : b);
      servizi.add(_Servizio(
        id: id,
        nome: '${primo['servizio_interno'] ?? altro['nome'] ?? ''}'.trim(),
        colore: StrisciaServizio.daTesto(primo['servizio_colore'] ?? altro['colore']),
        vendita: minima,
        card: card,
        ivaInclusa: altro['iva_inclusa'] == true, // nota 530
      ));
    }
    // i riquadri: dal prezzo di vendita piu' basso, come i box del gestionale
    servizi.sort((a, b) => _num(a.vendita).compareTo(_num(b.vendita)));
    return servizi;
  }

  bool _proprio(_Servizio s) =>
      (widget.servizioProprio ?? '').trim().isNotEmpty &&
      s.nome.toLowerCase() == widget.servizioProprio!.trim().toLowerCase();

  String _quanti(_Servizio s) => s.card.isEmpty && widget.attesa
      ? TestiAdmin.t('fornitori_in_arrivo')
      : TestiAdmin.t(s.card.length == 1 ? 'fornitori_1' : 'fornitori_n').replaceAll('{n}', '${s.card.length}');

  @override
  Widget build(BuildContext context) {
    final servizi = _servizi;
    // Nota 530: il box scelto (quello della card scelta, se no quello della spedizione) piu'
    // luminoso, gli altri spenti, come i box .selected e .dimmed del gestionale
    final acceso = servizi.where((sv) => sv.card.any((c) => identical(c, _scelta))).firstOrNull ??
        servizi.where(_proprio).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final sv in servizi) _riquadroServizio(sv, acceso),
    ]);
  }

  /// Nota 530: lo stesso box del cliente (ServizioCard: riga del colore alta quanto il box,
  /// sfumatura, prezzo verde), sotto il nome solo «3 fornitori»; aperto, dentro le card dei fornitori
  Widget _riquadroServizio(_Servizio sv, _Servizio? acceso) {
    final aperto = _aperti.contains(sv.id);
    final tenue = spedizioniTenue(context);
    final vendita = _venditaBox(sv);
    final dentro = AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: aperto
          ? Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Material(
                color: context.colori.card,
                shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: context.colori.bordo)),
                clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < sv.card.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: tenue.withValues(alpha: 0.25)),
                    _rigaFornitore(sv.card[i], _num(sv.card.first['prezzo'])),
                  ],
                  if (sv.card.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: widget.attesa
                          ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                          : Text(TestiAdmin.t('nessuna_card_fornitori'),
                              textAlign: TextAlign.center, style: TextStyle(color: tenue, fontSize: 13)),
                    ),
                  if (widget.piede != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                      child: widget.piede!(sv.id, sv.card.where((c) => identical(c, _scelta)).firstOrNull),
                    ),
                ]),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
    return ServizioCard(
      nome: sv.nome.isEmpty ? '-' : sv.nome,
      colore: sv.colore,
      prezzo: vendita == null ? '' : _euro(vendita),
      testoIva: sv.ivaInclusa ? TestiAdmin.t('iva_inclusa') : null,
      sottotitolo: _quanti(sv),
      scelto: identical(sv, acceso),
      spento: acceso != null && !identical(sv, acceso) && !aperto,
      aperto: aperto,
      conSpedisci: false,
      testoSpedisci: '',
      onTap: () => setState(() => aperto ? _aperti.remove(sv.id) : _aperti.add(sv.id)),
      sotto: dentro,
    );
  }

  /// Nota 510 V17: un tocco sceglie la card, un altro la toglie; la card mostra solo l'acquisto.
  ///
  /// Nota 510 V15: logo e titolo del corriere che porta il pacco (resolveCarrierLogo del gestionale);
  /// per gli aggregatori sotto «servizio · tramite <fornitore>». [costoMin]: la card piu' economica
  /// del servizio, per la differenza di costo del gestionale (calcolaRicaricoFornitore).
  Widget _rigaFornitore(Map<String, dynamic> c, num costoMin) {
    final scelta = identical(c, _scelta);
    final tenue = spedizioniTenue(context);
    final corriere = CorriereCard.di(c);
    final logo = corriere.logo;
    final fornitore = '${c['corriere'] ?? c['vettore'] ?? ''}'.trim();
    final servizio = '${c['servizio'] ?? ''}'.trim();
    final tramite = corriere.tramite ? TestiAdmin.t('tramite').replaceAll('{f}', CorriereCard.nomeFornitore(fornitore)) : '';
    final sottotitolo = [if (servizio.isNotEmpty) servizio, if (tramite.isNotEmpty) tramite].join(' · ');
    // gestionale: +€ (costo della card - costo della piu' economica) sul totale, in arancio
    final costo = _num(c['prezzo']);
    final ricarico = costo > costoMin ? ((costo - costoMin) * 100).round() / 100 : 0;
    final tempi = '${c['tempi'] ?? ''}'.trim();
    Widget cifra(String etichetta, dynamic valore, {bool forte = false}) =>
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(etichetta, style: TextStyle(fontSize: 11, color: tenue)),
          Text(valore == null ? '-' : _euro(valore),
              style: TextStyle(fontSize: forte ? 15 : 13, fontWeight: forte ? FontWeight.w700 : FontWeight.w500,
                  color: forte ? Stile.verdeTesto : context.colori.testo)),
        ]);
    final voci = vociCosti(c);
    final costiAperti = _costiAperti.contains(c);
    final scheda = InkWell(
      onTap: () => _tocca(c),
      child: Container(
        // la card scelta ha il bordo verde, come nel gestionale
        decoration: BoxDecoration(
            borderRadius: Stile.angoli,
            border: Border.all(color: scelta ? Stile.verde : Colors.transparent, width: 2),
            color: scelta ? Stile.verde.withValues(alpha: 0.08) : null),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (logo.startsWith('http') || logo.startsWith('/'))
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Image.network(logo.startsWith('/') ? Api.indirizzo(logo) : logo,
                  width: 40, height: 26, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 40)),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(corriere.tramite ? corriere.nome : fornitore,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.colori.testo)),
              if (sottotitolo.isNotEmpty) Text(sottotitolo, style: TextStyle(fontSize: 12, color: tenue)),
              if (ricarico > 0)
                Text(TestiAdmin.t('sul_totale').replaceAll('{e}', _euro(ricarico)),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: CorriereCard.arancio)),
              if (tempi.isNotEmpty) Text(tempi, style: TextStyle(fontSize: 12, color: tenue)),
              if (scelta)
                Text(TestiAdmin.t('scelta'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Stile.verdeTesto)),
            ]),
          ),
          const SizedBox(width: 6),
          // Nota 510 V17: nella card solo l'acquisto, come nel gestionale; la vendita sta nel box
          cifra(TestiAdmin.t('acquisto'), c['prezzo']),
        ]),
      ),
    );
    if (voci.isEmpty) return scheda;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      scheda,
      // Nota 510 V24: il «Dettaglio Costi» del gestionale (suggerimento al passaggio del mouse),
      // qui col collapse: le voci del fornitore nel loro ordine e il Totale
      InkWell(
        onTap: () => setState(() => costiAperti ? _costiAperti.remove(c) : _costiAperti.add(c)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(60, 0, 10, 6),
          child: Row(children: [
            Text(TestiAdmin.t('dettaglio_costi'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Stile.verdeTesto)),
            Icon(costiAperti ? Icons.expand_less : Icons.expand_more, size: 18, color: Stile.verdeTesto),
          ]),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: costiAperti
            ? Padding(
                padding: const EdgeInsets.fromLTRB(60, 0, 10, 10),
                child: Column(children: [
                  for (final (descrizione, importo) in voci)
                    _rigaCosto(descrizione, importo, tenue),
                  Divider(height: 8, color: tenue.withValues(alpha: 0.4)),
                  _rigaCosto(TestiAdmin.t('totale'), voci.fold<num>(0, (a, v) => a + v.$2), tenue, forte: true),
                ]),
              )
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }

  Widget _rigaCosto(String descrizione, num importo, Color tenue, {bool forte = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(children: [
          Expanded(
            child: Text(descrizione,
                style: TextStyle(fontSize: 12, color: forte ? context.colori.testo : tenue,
                    fontWeight: forte ? FontWeight.w700 : FontWeight.w400)),
          ),
          Text(_euro(importo),
              style: TextStyle(fontSize: 12, color: context.colori.testo,
                  fontWeight: forte ? FontWeight.w700 : FontWeight.w500)),
        ]),
      );
}

/// Nota 510 V24: voci del «Dettaglio Costi» di una card, come mostraTooltipBreakdown del gestionale
/// (custom-form-servizi.js): il breakdown del fornitore nel suo ordine, descrizione (o name) e
/// importo (o amount), senza la riga TOTALE del fornitore (il Totale e' la somma delle voci).
/// Senza breakdown nessun dettaglio, come nel gestionale.
List<(String, num)> vociCosti(Map<String, dynamic> c) {
  final dettaglio = c['breakdown'];
  if (dettaglio is! List) return const [];
  final voci = <(String, num)>[];
  for (final v in dettaglio) {
    if (v is! Map) continue;
    final descrizione = '${v['descrizione'] ?? v['name'] ?? ''}'.trim();
    if (descrizione.toUpperCase() == 'TOTALE') continue;
    final grezzo = v['importo'] ?? v['amount'];
    final importo = grezzo is num ? grezzo : num.tryParse('${grezzo ?? ''}') ?? 0;
    voci.add((descrizione, importo));
  }
  return voci;
}

/// Nota 510 V12: un servizio coi suoi fornitori (un box del gestionale)
class _Servizio {
  _Servizio(
      {required this.id,
      required this.nome,
      required this.colore,
      required this.vendita,
      required this.card,
      this.listino,
      this.ivaInclusa = false});

  /// Nota 530: totale da listino (base quando si sceglie un'altra card); null = come prima
  final dynamic listino;
  final bool ivaInclusa;

  final String id;
  final String nome;
  final Color colore;
  final dynamic vendita;
  final List<Map<String, dynamic>> card;
}

/// Nota 510 V15: il corriere vero di una card dei fornitori, con la stessa regola del gestionale
/// (resolveCarrierLogo in custom-form-servizi.js): prima il nome del fornitore, poi codice e nome
/// del servizio; International Plus di Poste e' DHL solo dove consegna DHL (rete_consegna).
class CorriereCard {
  const CorriereCard(this.nome, this.logo, {this.tramite = false});

  final String nome;
  final String logo;

  /// vero se il pacco lo porta un corriere diverso dal fornitore (aggregatore)
  final bool tramite;

  /// colore della differenza di costo nel gestionale (badge «+€ sul totale»)
  static const arancio = Color(0xFFFFA726);

  static const _l = '/static/img/corrieri/';

  // (parola cercata, nome del corriere, logo): nell'ordine del gestionale
  static const _dalFornitore = [
    ('BRT', 'BRT', 'brt.png'),
    ('DPD', 'DPD', 'dpd.png'),
    ('UPS', 'UPS', 'ups.png'),
    ('DHL', 'DHL', 'dhl.png'),
    ('FEDEX', 'FedEx', 'fedex.png'),
    ('SDA', 'Poste Italiane', 'poste_italiane.png'),
    ('POSTE', 'Poste Italiane', 'poste_italiane.png'),
    ('INPOST', 'InPost', 'inpost.png'),
  ];
  static const _dalServizio = [
    ('DPD', 'DPD', 'dpd.png'),
    ('BRT', 'BRT', 'brt.png'),
    ('UPS', 'UPS', 'ups.png'),
    ('DHL', 'DHL', 'dhl.png'),
    ('FEDEX', 'FedEx', 'fedex.png'),
    ('INPOST', 'InPost', 'inpost.png'),
    ('POSTNL', 'PostNL', 'postnl.png'),
    ('SEUR', 'SEUR', 'seur.png'),
    ('CORREOS', 'Correos', 'correos.png'),
    ('SDA', 'Poste Italiane', 'poste_italiane.png'),
    ('POSTE', 'Poste Italiane', 'poste_italiane.png'),
    ('TNT', 'TNT', 'fedex.png'), // TNT e' FedEx: nel gestionale ha il logo FedEx
  ];

  /// Nomi dei fornitori scritti come nel gestionale
  static const _nomiFornitori = {
    'SPEDIREPRO': 'SpedirePro',
    'SPEDIRE PRO': 'SpedirePro',
    'SPEDIAMOPRO': 'SpediamoPro',
    'MONDOSPEDIZIONI': 'MondoSpedizioni',
    'MONDO SPEDIZIONI': 'MondoSpedizioni',
    'PACKLINK': 'Packlink',
    'EASY RIDER': 'EasyRider',
    'EASYRIDER': 'EasyRider',
    'CARGO': 'Cargo',
    'KUEHNE NAGEL': 'Kuehne+Nagel',
  };

  static String nomeFornitore(String f) => _nomiFornitori[f.trim().toUpperCase()] ?? f;

  static CorriereCard di(Map<String, dynamic> c) {
    final corriere = '${c['corriere'] ?? ''}'.toUpperCase();
    final sc = '${c['fornitore_service_code'] ?? ''}'.toUpperCase();
    final sn = '${c['servizio_fornitore'] ?? c['nome_servizio'] ?? c['servizio'] ?? ''}'.toUpperCase();
    final ripiego = '${c['logo_url'] ?? ''}';
    if (sc.contains('POSTE_DHL_INT')) {
      return c['rete_consegna'] == 'POSTE'
          ? const CorriereCard('Poste Italiane', '${_l}poste_italiane.png', tramite: true)
          : const CorriereCard('DHL', '${_l}dhl.png', tramite: true);
    }
    for (final (parola, nome, logo) in _dalFornitore) {
      if (corriere.contains(parola)) return CorriereCard(nome, '$_l$logo');
    }
    for (final (parola, nome, logo) in _dalServizio) {
      if (sc.contains(parola) || sn.contains(parola)) return CorriereCard(nome, '$_l$logo', tramite: true);
    }
    // il vettore salvato con la quotazione (Cargo: Kuehne Nagel), se diverso dal fornitore
    final vettore = '${c['vettore'] ?? ''}'.trim();
    if (vettore.isNotEmpty && vettore.toUpperCase() != corriere.trim()) {
      final kn = vettore.toUpperCase().contains('KUEHNE');
      return CorriereCard(kn ? 'Kuehne+Nagel' : vettore, kn ? '${_l}kuehne_nagel.png' : ripiego, tramite: true);
    }
    return CorriereCard('${c['corriere'] ?? ''}', ripiego);
  }
}

