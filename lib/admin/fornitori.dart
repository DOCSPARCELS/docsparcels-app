import 'package:flutter/material.dart';

import '../schermate/profilo.dart' show SchermataProfiloState;
import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/un_tocco.dart';
import '../widget/barra.dart';
import '../widget/pulsanti.dart';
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
  /// Nota 623: il campo di mittente o destinatario nominato dall'errore della generazione
  /// («Provincia destinatario: valore troppo lungo…» -> 'dest_provincia'); null se non c'e'
  static String? campoDaErrore(String messaggio) {
    final m = RegExp(r'(societ[aà]|contatto|indirizzo|cap|citt[aà]|provincia|telefono|cellulare|email)\s*(\(?\s*)(mittente|destinatario)',
            caseSensitive: false)
        .firstMatch(messaggio);
    if (m == null) return null;
    final lato = m.group(3)!.toLowerCase() == 'mittente' ? 'mitt' : 'dest';
    final nome = m.group(1)!.toLowerCase();
    final campo = switch (nome) {
      'società' || 'societa' => 'societa',
      'città' || 'citta' => 'citta',
      'cellulare' => 'telefono',
      _ => nome,
    };
    return '${lato}_$campo';
  }

  const SchermataFornitori(
      {super.key,
      required this.spedizioneId,
      required this.generata,
      this.servizio,
      this.fiscali = const {},
      this.calcolaSubito = false,
      this.correggi});

  final int spedizioneId;

  /// Nota 623: dati corretti (CAP, citta' o colli): le card si ricalcolano all'apertura
  final bool calcolaSubito;

  /// Nota 623: errore della generazione su un dato: «Correggi» chiude e porta al campo
  /// (es. 'dest_provincia'), col messaggio del server
  final void Function(String campo, String messaggio)? correggi;

  /// Nota 510 V17: carburante e IVA del pagante (staff.fiscali del dettaglio), per lo scorporo
  final Map<String, dynamic> fiscali;

  /// Nome del servizio della spedizione (quello del gestionale), per segnarne il riquadro
  final String? servizio;

  /// Spedizione gia' generata: le card si vedono, ma non si conferma piu'
  final bool generata;

  @override
  State<SchermataFornitori> createState() => _SchermataFornitoriState();
}

class _SchermataFornitoriState extends State<SchermataFornitori> with UnTocco<SchermataFornitori> {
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
    if (widget.calcolaSubito) {
      _calcola();
    } else {
      _carica();
    }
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

  /// Nota 617 V3: card calcolate in quel momento (i corrieri rispondono in qualche secondo)
  bool _calcolo = false;

  Future<void> _calcola() async {
    setState(() => _calcolo = true);
    try {
      await Api.calcolaFornitoriStaff(widget.spedizioneId);
      if (mounted) await _carica();
    } on ErroreApi catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.messaggio ?? TestiAdmin.t('errore_caricamento'), textAlign: TextAlign.center)));
      }
    } finally {
      if (mounted) setState(() => _calcolo = false);
    }
  }

  /// Nota 617 V3: «Salva»: il fornitore scelto resta sulla spedizione, che resta fra le incomplete
  Future<void> _salvaScelta() async {
    final c = _scelta;
    if (c == null) return;
    setState(() => _invio = true);
    try {
      await Api.salvaFornitoreStaff(widget.spedizioneId, c);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(TestiAdmin.t('fornitore_salvato'))));
      Navigator.pop(context, true);
    } on ErroreApi catch (e) {
      if (mounted) await _erroreConferma(e);
    } finally {
      if (mounted) setState(() => _invio = false);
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
      // Nota 510 V27: l'errore resta finche' non si chiude; se e' il punto salvato che non va
      // col servizio, il pulsante «Togli il punto» lo toglie subito
      if (mounted) await _erroreConferma(e);
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }


  Future<void> _erroreConferma(ErroreApi e) async {
    final ruolo = e.corpo?['punto_da_togliere'] as String?;
    final messaggio = e.messaggio ?? TestiAdmin.t('errore_caricamento');
    final campo = widget.correggi == null || ruolo != null ? null : SchermataFornitori.campoDaErrore(messaggio);
    final togli = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (d) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        icon: const Icon(Icons.info_outline, color: CorriereCard.arancio, size: 44),
        content: Text(e.messaggio ?? TestiAdmin.t('errore_caricamento'), textAlign: TextAlign.center),
        actions: [
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(d, false),
                child: Text(TestiAdmin.t('chiudi')),
              ),
            ),
            if (ruolo != null || campo != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(d, true),
                  child: Text(TestiAdmin.t(ruolo != null ? 'togli_punto' : 'correggi')),
                ),
              ),
            ],
          ]),
        ],
      ),
    );
    // Nota 623: «Correggi» porta al campo da correggere (mittente o destinatario), non resta qui
    if (togli == true && campo != null && mounted) {
      widget.correggi!(campo, messaggio);
      Navigator.pop(context);
      return;
    }
    if (togli != true || ruolo == null || !mounted) return;
    try {
      await Api.togliPunto(widget.spedizioneId, ruolo);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(TestiAdmin.t('punto_tolto_riprova'), textAlign: TextAlign.center)));
    } on ErroreApi catch (e2) {
      if (mounted) await _erroreConferma(e2);
    }
  }

  String _servizioDi(Map<String, dynamic> c) => _card.firstWhere((x) => identical(x.$2, c)).$1;

  @override
  Widget build(BuildContext context) => Scaffold(
        // Nota 623: la schermata si chiama «Servizi» (mai «Fornitori»)
        appBar: barraApp(context, titolo: TestiAdmin.t('servizi')),
        bottomNavigationBar: widget.generata || _card.isEmpty || !HomeStaff.puoGenerare
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  // Nota 617 V3: scelta la card, «Salva» (resta incompleta col fornitore) o «Genera»
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        onPressed: _scelta == null || _invio ? null : _salvaScelta,
                        child: Text(TestiAdmin.t('salva')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _scelta == null || _invio || occupato ? null : () => unTocco(_conferma),
                        child: _invio || occupato
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                            : Text(TestiAdmin.t('genera')),
                      ),
                    ),
                  ]),
                ),
              ),
        body: _attesa
            ? const Center(child: CircularProgressIndicator())
            : _errore != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_errore!, textAlign: TextAlign.center)))
                : _card.isEmpty
                    // Nota 617 V3: niente card (anche senza servizio): «Calcola» come nel form del gestionale
                    ? Center(
                        child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(TestiAdmin.t('nessuna_card_fornitori'), textAlign: TextAlign.center),
                              if (!widget.generata) ...[
                                const SizedBox(height: 20),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                                  onPressed: _calcolo ? null : _calcola,
                                  icon: _calcolo
                                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Icon(Icons.calculate_outlined),
                                  label: Text(TestiAdmin.t(_calcolo ? 'calcolo_card_in_corso' : 'calcola_card')),
                                ),
                              ],
                            ])))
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
                            // Conferma resta solo se la spedizione non e' generata e c'e' il permesso.
                            // Nota 623: sulle generate resta scelto solo il fornitore usato davvero
                            onScegli: widget.generata ? (_) {} : (c) => setState(() => _scelta = c),
                            fattore: ElencoServiziFornitori.fattoreFiscale(widget.fiscali),
                          ),
                        ]),
                      ),
      );
}

/// Nota 510 V27: conferma prima di togliere il punto salvato (scheda della spedizione)
Future<bool?> chiediTogliPunto(BuildContext context) => showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(TestiAdmin.t('togli_punto_domanda'), textAlign: TextAlign.center),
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
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(d, true),
                child: Text(TestiAdmin.t('togli_punto')),
              ),
            ),
          ]),
        ],
      ),
    );

/// Nota 510 V12/V13: i servizi coi loro fornitori, come i box del gestionale. Lo usano la schermata
/// Fornitori (Da confermare, Spedizioni, Trova), il Preventivo e la Nuova spedizione dello staff.
/// - Servizi dal prezzo di vendita piu' basso (renderizzaBoxServizi), card dal prezzo d'acquisto
///   piu' basso (renderTariffeCompatte), nome e colore dalla tabella servizi del gestionale.
/// Nota 510 V26: lo stesso box del servizio del cliente (passo 4 della nuova spedizione): nome,
/// tipo di consegna e giorni, prezzo con «IVA incl.»; per lo staff in basso la freccia verde che
/// apre il box con dentro le card dei fornitori. Si apre un box alla volta. Nella card scelta
/// (bordo verde chiaro) il pulsante «Spedisci» c'e' solo nel preventivo ([spedisci]), con
/// accanto la freccia del dettaglio dei costi; nelle altre card la freccia sta sotto il prezzo.
class ElencoServiziFornitori extends StatefulWidget {
  /// Nota 623 (regola della nota 621 V2): quanto aggiungere al totale scegliendo un fornitore piu'
  /// caro, perche' il guadagno resti la stessa percentuale del piu' economico:
  /// totale = totale col piu' economico x costo scelto / costo piu' economico. 0 se non e' piu' caro.
  /// E' lo stesso conto del server (ricarico_stessa_percentuale) all'invio e nel gestionale.
  static num ricarico621(num totaleMin, num costoMin, num costo) {
    if (costoMin <= 0 || costo <= costoMin || totaleMin <= 0) return 0;
    return (totaleMin * (costo / costoMin - 1) * 100).round() / 100;
  }

  /// Nota 623 V2: servizi Point (Home to Point, Point to Home, Point to Point...)
  static const serviziPoint = {14, 810, 811, 812, 813, 814};

  /// Nota 623 V2: il ricarico della card scelta. Sui servizi Point la card e' la rete del punto e
  /// resta la formula di prima, la differenza di costo (la stessa accanto al punto); per il cambio
  /// di fornitore normale la regola 621 V2 ([ricarico621]). Come ricarico_stessa_percentuale del server.
  static num ricaricoPer(Object? servizioId, num totaleMin, num costoMin, num costo) {
    if (serviziPoint.contains(int.tryParse('${servizioId ?? ''}'))) {
      if (costoMin <= 0 || costo <= costoMin) return 0;
      return ((costo - costoMin) * 100).round() / 100;
    }
    return ricarico621(totaleMin, costoMin, costo);
  }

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
      this.spedisci,
      this.salva,
      this.predefinita = false,
      this.onApri,
      this.apertoIniziale});

  /// Nota 530: i servizi del cliente della spedizione (GET /app/api/admin/spedizione/<id>/servizi),
  /// come i box del gestionale: solo questi, nel loro ordine, col totale di vendita; un servizio
  /// senza fornitori resta solo se e' quello della spedizione (_applicaRegolaBoxConFornitori)
  final List<Map<String, dynamic>>? servizi;

  /// Nota 510 V19 (Preventivo dello staff): anche i servizi di [nomi] senza card, perche' l'elenco
  /// e' l'unico elenco delle tariffe; [attesa]: le card dei fornitori stanno arrivando
  final bool tuttiIServizi;
  final bool attesa;

  /// Nota 510 V26 (solo Preventivo): «Spedisci» dentro la card del fornitore scelto del box
  /// aperto. [scelta] e' la card scelta col tocco, null se e' quella predefinita (la piu' economica)
  final void Function(String servizioId, Map<String, dynamic>? scelta)? spedisci;

  /// Nota 617 V3: nel Preventivo dello staff «Salva» accanto a «Spedisci», sotto la card scelta
  final void Function(String servizioId, Map<String, dynamic>? scelta)? salva;

  /// Nota 510 V26: senza una card scelta nel box aperto, vale scelta la piu' economica (si vede
  /// col bordo verde e, nel preventivo, col pulsante Spedisci)
  final bool predefinita;

  /// Nota 510 V26: un box si e' aperto (Nuova spedizione: il servizio diventa quello scelto)
  final void Function(String servizioId)? onApri;

  /// Nota 510 V26: box aperto all'inizio (il servizio gia' scelto)
  final String? apertoIniziale;

  /// Nota 510 V17: (1 + carburante%) x (1 + IVA%) come _parametriFiscaliCorrenti del gestionale.
  /// La vendita del box nel dettaglio e' netta: la differenza (lorda) si scorpora con questo.
  /// Nel Preventivo il box mostra il totale, quindi 1.
  final num fattore;

  static num fattoreFiscale(Map<String, dynamic> f) {
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    // nota 561 V2: picco sulla tariffa, carburante su tariffa piu' picco
    var fattore = (1 + n(f['perc_picco']) / 100) * (1 + n(f['perc_carburante']) / 100);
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

  /// id -> (nome, colore, vendita, consegna, tempo) del servizio quando le card non li portano
  final Map<String, Map<String, dynamic>> nomi;

  @override
  State<ElencoServiziFornitori> createState() => _ElencoServiziFornitoriState();
}

class _ElencoServiziFornitoriState extends State<ElencoServiziFornitori> {
  /// Nota 510 V26: un box aperto alla volta
  String? _aperto;

  /// scelta locale quando il genitore non la tiene (Preventivo)
  Map<String, dynamic>? _locale;

  /// Nota 632: la card toccata per ultima ha sempre il dettaglio dei costi aperto, anche quando
  /// non si puo' scegliere (spedizione generata: resta scelto il fornitore usato davvero)
  Map<String, dynamic>? _vista;

  Map<String, dynamic>? get _scelta => widget.onScegli != null ? widget.scelta : _locale;

  @override
  void initState() {
    super.initState();
    _aperto = widget.apertoIniziale;
  }

  /// Un tocco sceglie la card, un secondo tocco la toglie
  void _tocca(Map<String, dynamic> c) {
    setState(() => _vista = identical(c, _vista) ? null : c);
    final nuova = identical(c, _scelta) ? null : c;
    if (widget.onScegli != null) {
      widget.onScegli!(nuova);
    } else {
      setState(() => _locale = nuova);
    }
  }

  /// Nota 510 V26: la card che vale scelta nel box: quella toccata, se no (con [predefinita])
  /// la piu' economica
  Map<String, dynamic>? _sceltaDi(_Servizio sv) {
    final esplicita = sv.card.where((c) => identical(c, _scelta)).firstOrNull;
    if (esplicita != null) return esplicita;
    return widget.predefinita ? sv.card.firstOrNull : null;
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
      // Nota 623: regola 621 V2, come il gestionale (stessa percentuale di guadagno)
      final lordo = ElencoServiziFornitori.ricaricoPer(sv.id, _num(sv.listino), costoMin, costo);
      return ((_num(sv.listino) + lordo) * 100).round() / 100;
    }
    final base = _num(sv.vendita);
    final scelta = sv.card.where((c) => identical(c, _scelta)).firstOrNull;
    if (scelta == null) return base;
    final costoMin = _num(sv.card.first['prezzo']);
    final costo = _num(scelta['prezzo']);
    // Nota 623: regola 621 V2 (stessa percentuale di guadagno) sulla vendita del box
    return ((base + ElencoServiziFornitori.ricaricoPer(sv.id, base, costoMin, costo)) * 100).round() / 100;
  }

  static num _num(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;

  String _euro(dynamic v) => SchermataProfiloState.euro(_num(v), 'it');

  List<_Servizio> _servizi(Testi t) {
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
          consegna: scrittaServizio(s, t.t),
          tempo: s['tempo_consegna'] as String?,
          picco: scrittaPicco(s, t.t, _euro),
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
        consegna: altro['consegna'] as String?,
        tempo: altro['tempo'] as String?,
        picco: altro['picco'] as String?,
      ));
    }
    // i riquadri: dal prezzo di vendita piu' basso, come i box del gestionale
    servizi.sort((a, b) => _num(a.vendita).compareTo(_num(b.vendita)));
    return servizi;
  }

  bool _proprio(_Servizio s) =>
      (widget.servizioProprio ?? '').trim().isNotEmpty &&
      s.nome.toLowerCase() == widget.servizioProprio!.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final servizi = _servizi(Testi.di(context));
    // Nota 530: il box acceso (quello aperto, se no quello della card scelta o della spedizione)
    // piu' luminoso, gli altri spenti, come i box .selected e .dimmed del gestionale
    final acceso = servizi.where((sv) => sv.id == _aperto).firstOrNull ??
        servizi.where((sv) => sv.card.any((c) => identical(c, _scelta))).firstOrNull ??
        servizi.where(_proprio).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final sv in servizi) _riquadroServizio(sv, acceso),
    ]);
  }

  /// Nota 510 V26: il box del cliente (ServizioCard); aperto, dentro le card dei fornitori
  Widget _riquadroServizio(_Servizio sv, _Servizio? acceso) {
    final aperto = _aperto == sv.id;
    final tenue = spedizioniTenue(context);
    final vendita = _venditaBox(sv);
    final scelta = _sceltaDi(sv);
    final dentro = AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: aperto
          ? Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final c in sv.card)
                  _cardFornitore(sv, c, _num(sv.card.first['prezzo']), identical(c, scelta), _num(sv.listino ?? sv.vendita)),
                if (sv.card.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: widget.attesa
                        ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                        : Text(TestiAdmin.t('nessuna_card_fornitori'),
                            textAlign: TextAlign.center, style: TextStyle(color: tenue, fontSize: 13)),
                  ),
              ]),
            )
          : const SizedBox(width: double.infinity),
    );
    return ServizioCard(
      nome: sv.nome.isEmpty ? '-' : sv.nome,
      colore: sv.colore,
      prezzo: vendita == null ? '' : _euro(vendita),
      testoIva: sv.ivaInclusa ? TestiAdmin.t('iva_inclusa') : null,
      sottotitolo: sv.consegna,
      tempo: sv.tempo,
      picco: sv.picco,
      scelto: identical(sv, acceso),
      spento: acceso != null && !identical(sv, acceso),
      aperto: aperto,
      conSpedisci: false,
      testoSpedisci: '',
      onTap: () {
        setState(() => _aperto = aperto ? null : sv.id);
        if (!aperto) widget.onApri?.call(sv.id);
      },
      sotto: dentro,
    );
  }

  static const double _altezzaPulsante = 40;

  /// Bordo leggero della card scelta
  Color get _bordoScelta => Stile.verde.withValues(alpha: 0.55);

  /// Nota 510 V17/V26: la card di un fornitore. Un tocco la sceglie, un altro la toglie.
  /// Logo e nome del corriere che porta il pacco (resolveCarrierLogo del gestionale); sotto il
  /// servizio e, per gli aggregatori, il nome del fornitore (senza «tramite»); la differenza di
  /// costo sulla card piu' economica in arancio (calcolaRicaricoFornitore). A destra solo il prezzo
  /// d'acquisto, che sparisce quando il dettaglio dei costi e' aperto (il totale e' gia' sotto).
  Widget _cardFornitore(_Servizio sv, Map<String, dynamic> c, num costoMin, bool scelta, num totaleMin) {
    final tenue = spedizioniTenue(context);
    final corriere = CorriereCard.di(c);
    final logo = corriere.logo;
    final fornitore = '${c['corriere'] ?? c['vettore'] ?? ''}'.trim();
    final servizio = '${c['servizio'] ?? ''}'.trim();
    final costo = _num(c['prezzo']);
    // Nota 623: «+€ sul totale» con la regola 621 V2, lo stesso conto del gestionale e del totale finale
    final ricarico = ElencoServiziFornitori.ricaricoPer(sv.id, totaleMin, costoMin, costo); // nota 623 V2: point
    final tempi = '${c['tempi'] ?? ''}'.trim();
    final voci = vociCosti(c);
    // Nota 569: niente freccina del dettaglio: la card scelta apre insieme il dettaglio dei costi
    // e «Spedisci con <fornitore>» (nel colore del servizio); un altro tocco la richiude
    // Nota 632: la card toccata si apre sempre; senza le voci del fornitore resta il totale
    final aperti = (scelta && voci.isNotEmpty) || identical(c, _vista);
    final conSpedisci = scelta && (widget.spedisci != null || widget.salva != null);
    final prezzo = Text(_euro(c['prezzo']), style: TextStyle(fontSize: 14, color: context.colori.testo));

    final intestazione = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (logo.startsWith('http') || logo.startsWith('/'))
        Padding(
          padding: const EdgeInsets.only(right: 10, top: 2),
          child: Image.network(logo.startsWith('/') ? Api.indirizzo(logo) : logo,
              width: 40, height: 26, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox(width: 40)),
        ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(corriere.tramite ? corriere.nome : fornitore,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.colori.testo)),
          if (servizio.isNotEmpty) Text(servizio, style: TextStyle(fontSize: 12, color: tenue)),
          // Nota 510 V26: il nome dell'aggregatore sotto, senza «tramite»
          if (corriere.tramite && fornitore.isNotEmpty)
            Text(CorriereCard.nomeFornitore(fornitore), style: TextStyle(fontSize: 12, color: tenue)),
          if (ricarico > 0)
            Text(TestiAdmin.t('sul_totale').replaceAll('{e}', _euro(ricarico)),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: CorriereCard.arancio)),
          if (tempi.isNotEmpty) Text(tempi, style: TextStyle(fontSize: 12, color: tenue)),
        ]),
      ),
      const SizedBox(width: 8),
      // a destra il prezzo e, nella card scelta, la scritta «Scelta» (nota 569)
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        prezzo,
        if (scelta) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            // Nota 623: verde con la scritta bianca, uguale ovunque
            decoration: BoxDecoration(color: Stile.verdePulsanti, borderRadius: BorderRadius.circular(10)),
            child: Text(TestiAdmin.t('scelta'),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ]),
    ]);

    final dettaglio = aperti
        ? Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(children: [
              Divider(height: 8, color: tenue.withValues(alpha: 0.4)),
              for (final (descrizione, importo) in voci) _rigaCosto(descrizione, importo, tenue),
              _rigaCosto(TestiAdmin.t('totale'), voci.isEmpty ? costo : voci.fold<num>(0, (a, v) => a + v.$2), tenue,
                  forte: true),
            ]),
          )
        : const SizedBox(width: double.infinity);

    final contenuto = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      intestazione,
      AnimatedSize(duration: const Duration(milliseconds: 200), alignment: Alignment.topCenter, child: dettaglio),
      if (conSpedisci) ...[
        const SizedBox(height: 12),
        Row(children: [
          if (widget.salva != null)
            Expanded(
              child: SizedBox(
                height: _altezzaPulsante,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: sv.colore,
                      side: BorderSide(color: sv.colore, width: 1.5),
                      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli)),
                  onPressed: () => widget.salva!(sv.id, identical(c, _scelta) ? c : null),
                  child: Text(TestiAdmin.t('salva'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          if (widget.salva != null && widget.spedisci != null) const SizedBox(width: 12),
          if (widget.spedisci != null)
            Expanded(
              // Nota 569: fondo e bordo del colore del servizio, testo leggibile sopra
              child: PulsanteInRilievo(
                altezza: _altezzaPulsante,
                colore: sv.colore,
                onPressed: () => widget.spedisci!(sv.id, identical(c, _scelta) ? c : null),
                // Nota 617 V3: solo «Spedisci», il fornitore e' quello della card scelta
                child: Text(TestiAdmin.t('spedisci'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _testoSu(sv.colore))),
              ),
            ),
        ]),
      ],
    ]);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        // Nota 510 V26: bordo sottile e chiaro (verde chiaro la scelta, grigio chiarissimo le
        // altre); la scelta ha lo stesso fondo verde chiaro su tutta la card
        color: scelta ? Color.alphaBlend(Stile.verde.withValues(alpha: 0.07), context.colori.card) : context.colori.card,
        shape: RoundedRectangleBorder(
            borderRadius: Stile.angoli,
            side: BorderSide(color: scelta ? _bordoScelta : context.colori.bordo.withValues(alpha: 0.6), width: 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _tocca(c),
          child: Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 12), child: contenuto),
        ),
      ),
    );
  }

  /// Nota 569: bianco sui colori scuri, quasi nero sui chiari (colori dei servizi)
  static Color _testoSu(Color fondo) =>
      fondo.computeLuminance() > 0.55 ? const Color(0xFF1E1E1E) : Colors.white;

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
      this.ivaInclusa = false,
      this.consegna,
      this.tempo,
      this.picco});

  /// Nota 510 V26: tipo di consegna e giorni, sotto il nome come nel box del cliente
  final String? consegna;
  final String? tempo;

  /// Nota 561: scritta del picco stagionale compreso nel prezzo
  final String? picco;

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

