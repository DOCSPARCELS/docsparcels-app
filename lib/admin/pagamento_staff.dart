import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/un_tocco.dart';
import '../widget/barra.dart';
import '../widget/pulsanti.dart';
import 'testi_admin.dart';

/// Nota 510 V10: nel dettaglio dello staff, spedizione non ancora generata: «Richiedi pagamento»
/// manda al cliente la richiesta di pagamento (carta o bonifico) con la stessa funzione del
/// gestionale (popup di Genera). Compare solo quando il gestionale dice che va chiesto
/// (cliente prepagato o in rimessa diretta, senza modalita' gia' decisa).
class RichiestaPagamentoStaff extends StatefulWidget {
  const RichiestaPagamentoStaff({super.key, required this.spedizioneId, this.spedizione = const {}});

  final int spedizioneId;

  /// Nota 510 V14: il dettaglio della spedizione (pagante, mittente, totale, generata)
  final Map<String, dynamic> spedizione;

  /// Nota 510 V14: senza codice cliente (occasionale) vale la «Richiesta di pagamento» del gestionale
  bool get occasionale => '${(spedizione['staff'] as Map?)?['pagante'] ?? ''}'.trim().isEmpty;

  @override
  State<RichiestaPagamentoStaff> createState() => _RichiestaPagamentoStaffState();
}

class _RichiestaPagamentoStaffState extends State<RichiestaPagamentoStaff> with UnTocco<RichiestaPagamentoStaff> {
  Map<String, dynamic>? _opzioni;
  bool _attesa = false;

  /// Nota 510 V16: data e modalita' di pagamento (solo occasionale)
  Map<String, dynamic>? _pagamento;

  void _caricaPagamento() {
    Api.pagamentoSpedizioneStaff(widget.spedizioneId).then((p) {
      if (mounted) setState(() => _pagamento = p);
    }).catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    // Nota 510 V18: per tutte le spedizioni, come i campi del form del gestionale
    _caricaPagamento();
    Api.opzioniPagamentoStaff(widget.spedizioneId).then((o) {
      if (mounted) setState(() => _opzioni = o);
    }).catchError((_) {});
  }

  Future<void> _chiedi() async {
    final t = Testi.di(context);
    final metodo = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
            child: Text(TestiAdmin.t('richiedi_pagamento_a').replaceAll('{c}', '${_opzioni?['societa'] ?? ''}'),
                textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ),
          for (final (m, icona) in [('carta', Icons.credit_card), ('bonifico', Icons.account_balance)])
            ListTile(
              leading: Icon(icona, color: Stile.verde),
              title: Text(t.t('metodo_$m')),
              onTap: () => Navigator.pop(c, m),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (metodo == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(TestiAdmin.t('richiedi_pagamento_domanda'), textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla'))),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('invia'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _attesa = true);
    try {
      await Api.richiediPagamentoStaff(widget.spedizioneId, metodo);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(TestiAdmin.t('richiesta_pagamento_inviata'), textAlign: TextAlign.center)));
      setState(() => _opzioni = {...?_opzioni, 'chiedere': false, 'inviata': true});
    } on ErroreApi catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.messaggio ?? t.errore(e.codice), textAlign: TextAlign.center)));
      }
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Nota 510 V16/V18: «Registra pagamento ricevuto» (o «Modifica pagamento» se gia' pagata)
  Widget _pulsanteRegistra(Map<String, dynamic> p, bool pagata) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44), shape: const RoundedRectangleBorder(borderRadius: Stile.angoli)),
        icon: const Icon(Icons.payments_outlined, size: 20),
        label: Text(TestiAdmin.t(pagata ? 'modifica_pagamento' : 'registra_pagamento')),
        onPressed: () async {
          final fatto = await Navigator.of(context).push<bool>(MaterialPageRoute(
              builder: (_) => SchermataRegistraPagamento(spedizioneId: widget.spedizioneId, stato: p)));
          if (fatto == true && mounted) _caricaPagamento();
        },
      );

  @override
  Widget build(BuildContext context) {
    // Nota 510 V18: il pagamento registrato si vede anche senza le opzioni della richiesta (V10)
    if (_opzioni == null && _pagamento == null) return const SizedBox.shrink();
    final o = _opzioni ?? const <String, dynamic>{};
    final attesa = (o['attesa'] as Map?)?.cast<String, dynamic>();
    // Nota 510 V14: occasionale: come il pulsante «Richiesta» del form della spedizione del gestionale.
    // Nota 510 V16: e come i campi Data e Modalita' di pagamento dello stesso form (contanti, carta...)
    if (widget.occasionale) {
      final p = _pagamento;
      final pagata = p != null && '${p['data_pagamento'] ?? ''}'.isNotEmpty;
      final chiesta = attesa != null || o['inviata'] == true;
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (pagata)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                  TestiAdmin.t('pagata_il')
                      .replaceAll('{d}', _dataBreve('${p['data_pagamento']}'))
                      .replaceAll('{m}', '${p['modalita_nome'] ?? ''}'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 14)),
            )
          else if (chiesta)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                  attesa?['inviata'] != null
                      ? TestiAdmin.t('pagamento_gia_chiesto').replaceAll('{q}', '${attesa!['inviata']}')
                      : TestiAdmin.t('richiesta_pagamento_inviata'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Stile.grigio, fontSize: 13)),
            ),
          if (!pagata && !chiesta) ...[
            PulsanteInRilievo(
              altezza: 44,
              onPressed: () async {
                final fatta = await Navigator.of(context).push<bool>(MaterialPageRoute(
                    builder: (_) => SchermataRichiestaPagamento(spedizioneId: widget.spedizioneId, spedizione: widget.spedizione)));
                if (fatta == true && mounted) setState(() => _opzioni = {...?_opzioni, 'inviata': true});
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.euro, size: 20),
                const SizedBox(width: 10),
                Text(TestiAdmin.t('richiesta_pagamento')),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          if (p != null && p['fatturata'] != true) _pulsanteRegistra(p, pagata),
          const SizedBox(height: 6),
          Text(TestiAdmin.t('occasionale_pagamento'),
              textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio, fontSize: 12)),
        ]),
      );
    }
    // Cliente con codice. Nota 510 V18: anche «Registra pagamento ricevuto», come nel form del
    // gestionale; «Richiedi pagamento» (V10) resta com'era: solo prima di generare, quando va chiesto.
    final p = _pagamento;
    final pagata = p != null && '${p['data_pagamento'] ?? ''}'.isNotEmpty;
    final chiesta = attesa != null || o['inviata'] == true;
    final richiedi = !pagata && !chiesta && o['chiedere'] == true && widget.spedizione['generata'] != true;
    final registra = p != null && p['fatturata'] != true;
    if (!pagata && !chiesta && !richiedi && !registra) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (pagata)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
                TestiAdmin.t('pagata_il')
                    .replaceAll('{d}', _dataBreve('${p['data_pagamento']}'))
                    .replaceAll('{m}', '${p['modalita_nome'] ?? ''}'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 14)),
          )
        else if (chiesta)
          // gia' chiesta: si dice quando, come nel gestionale
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
                attesa?['inviata'] != null
                    ? TestiAdmin.t('pagamento_gia_chiesto').replaceAll('{q}', '${attesa!['inviata']}')
                    : TestiAdmin.t('richiesta_pagamento_inviata'),
                textAlign: TextAlign.center,
                style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ),
        if (richiedi) ...[
          PulsanteInRilievo(
            altezza: 44,
            onPressed: _attesa || occupato ? null : () => unTocco(_chiedi),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _attesa || occupato
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.euro, size: 20),
              const SizedBox(width: 10),
              Text(TestiAdmin.t('richiedi_pagamento')),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        if (registra) _pulsanteRegistra(p, pagata),
      ]),
    );
  }
}

/// gg.mm.aa da YYYY-MM-DD
String _dataBreve(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2].padLeft(2, '0')}.${p[1].padLeft(2, '0')}.${p[0].substring(2)}' : iso;
}

/// Nota 510 V16: «Data pagamento» e «Modalita' pagamento» del form della spedizione del gestionale,
/// per tutte le spedizioni (V18; prima solo occasionale): stesse voci (tabella modalita_pagamento,
/// in ordine di nome), stessa regola
/// (insieme o nessuna, mai su una spedizione fatturata), stesso salvataggio lato server.
class SchermataRegistraPagamento extends StatefulWidget {
  const SchermataRegistraPagamento({super.key, this.spedizioneId = 0, required this.stato, this.salva});

  final int spedizioneId;
  final Map<String, dynamic> stato;

  /// Nota 510 V26: salvataggio diverso da quello della spedizione (la fattura: l'indirizzo del
  /// gestionale /api/fatture/<id>/pagamento); null = la spedizione [spedizioneId]
  final Future<Map<String, dynamic>> Function(String data, String modalita)? salva;

  @override
  State<SchermataRegistraPagamento> createState() => _SchermataRegistraPagamentoState();
}

class _SchermataRegistraPagamentoState extends State<SchermataRegistraPagamento> with UnTocco<SchermataRegistraPagamento> {
  late DateTime _data;
  String? _modalita;
  String _filtro = '';
  String? _errore;
  bool _invio = false;

  List<Map<String, dynamic>> get _elenco =>
      ((widget.stato['modalita'] as List?) ?? []).cast<Map<String, dynamic>>();

  @override
  void initState() {
    super.initState();
    _data = DateTime.tryParse('${widget.stato['data_pagamento'] ?? ''}') ?? DateTime.now();
    final m = '${widget.stato['modalita_pagamento'] ?? ''}';
    _modalita = m.isEmpty ? null : m;
  }

  String get _iso =>
      '${_data.year}-${_data.month.toString().padLeft(2, '0')}-${_data.day.toString().padLeft(2, '0')}';

  String _nome(String? id) => '${_elenco.where((m) => '${m['id']}' == id).firstOrNull?['nome'] ?? ''}';

  Future<void> _salva() async {
    if (_modalita == null) {
      setState(() => _errore = TestiAdmin.t('manca_modalita'));
      return;
    }
    final t = Testi.di(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(
            TestiAdmin.t('pagamento_domanda').replaceAll('{d}', _dataBreve(_iso)).replaceAll('{m}', _nome(_modalita)),
            textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla'))),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('salva_pagamento'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _invio = true);
    try {
      final r = widget.salva != null
          ? await widget.salva!(_iso, _modalita!)
          : await Api.registraPagamentoStaff(widget.spedizioneId, _iso, _modalita!);
      final avviso = (r['data'] as Map?)?['avviso'];
      if (!mounted) return;
      if (avviso != null) {
        setState(() => _errore = '$avviso');
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(TestiAdmin.t('pagamento_registrato'), textAlign: TextAlign.center)));
      Navigator.pop(context, true);
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? t.errore(e.codice));
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtro = _filtro.trim().toLowerCase();
    final voci = _elenco.where((m) => filtro.isEmpty || '${m['nome']}'.toLowerCase().contains(filtro)).toList();
    return Scaffold(
      appBar: barraApp(context, titolo: TestiAdmin.t('pagamento_ricevuto')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(TestiAdmin.t(widget.salva != null ? 'pagamento_spiegazione_fattura' : 'pagamento_spiegazione'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
              const SizedBox(height: 14),
              InkWell(
                onTap: () async {
                  final scelto = await showDatePicker(
                      context: context,
                      initialDate: _data,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 1)));
                  if (scelto != null) setState(() => _data = scelto);
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                      labelText: TestiAdmin.t('data_pagamento'), prefixIcon: const Icon(Icons.event_outlined)),
                  child: Text(_dataBreve(_iso)),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                decoration: InputDecoration(
                    labelText: TestiAdmin.t('modalita_pagamento'),
                    hintText: TestiAdmin.t('cerca_modalita'),
                    prefixIcon: const Icon(Icons.search)),
                onChanged: (v) => setState(() => _filtro = v),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              for (final m in voci)
                RadioListTile<String>(
                  dense: true,
                  value: '${m['id']}',
                  groupValue: _modalita,
                  onChanged: (v) => setState(() {
                    _modalita = v;
                    _errore = null;
                  }),
                  title: Text('${m['nome']}'),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_errore != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
                ),
              if (_modalita != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('${_dataBreve(_iso)} · ${_nome(_modalita)}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700)),
                ),
              PulsanteInRilievo(
                altezza: 48,
                onPressed: _invio || occupato ? null : () => unTocco(_salva),
                child: _invio || occupato
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(TestiAdmin.t('salva_pagamento')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Nota 510 V14: la «Richiesta di pagamento» del gestionale (popup-richiesta-pagamento.js,
/// apriPerSpedizione) per una spedizione senza codice cliente. Stesse scelte del gestionale:
/// fornitore (Fabrick e myPOS: link della carta; Intesa e Mediobanca: estremi del bonifico),
/// canale (email o WhatsApp), recapito scritto a mano, importo, lingua. Stessi indirizzi.
class SchermataRichiestaPagamento extends StatefulWidget {
  const SchermataRichiestaPagamento({super.key, required this.spedizioneId, required this.spedizione});

  final int spedizioneId;
  final Map<String, dynamic> spedizione;

  @override
  State<SchermataRichiestaPagamento> createState() => _SchermataRichiestaPagamentoState();
}

class _SchermataRichiestaPagamentoState extends State<SchermataRichiestaPagamento> with UnTocco<SchermataRichiestaPagamento> {
  static const _fornitori = [
    ('fabrick', 'Fabrick', 'carta_link'),
    ('mypos', 'myPOS', 'carta_link'),
    ('intesa', 'Intesa', 'bonifico_estremi'),
    ('mediobanca', 'Mediobanca', 'bonifico_estremi'),
  ];
  static const _lingue = [('IT', 'Italiano'), ('EN', 'English'), ('ES', 'Español'), ('FR', 'Français'), ('DE', 'Deutsch')];

  String _fornitore = 'fabrick';
  String _canale = 'email';
  String _lingua = 'IT';
  late final TextEditingController _email;
  late final TextEditingController _telefono;
  late final TextEditingController _importo;
  String? _errore;
  bool _invio = false;

  /// Lato del pagante, come nel gestionale (fatturazione 1 mittente, 2 destinatario)
  Map<String, dynamic> get _pagante {
    final fatt = '${(widget.spedizione['staff'] as Map?)?['fatturazione'] ?? '1'}';
    return ((fatt == '2' ? widget.spedizione['dest'] : widget.spedizione['mitt']) as Map?)?.cast<String, dynamic>() ?? {};
  }

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: '${_pagante['email'] ?? ''}'.trim());
    _telefono = TextEditingController(text: '${_pagante['telefono'] ?? ''}'.trim());
    final totale = widget.spedizione['totale'];
    _importo = TextEditingController(
        text: totale is num && totale > 0 ? totale.toStringAsFixed(2).replaceAll('.', ',') : '');
  }

  @override
  void dispose() {
    _email.dispose();
    _telefono.dispose();
    _importo.dispose();
    super.dispose();
  }

  /// Come sembraFisso() del gestionale: solo i numeri italiani, cellulari iniziano per 3
  static bool _sembraFisso(String v) {
    var cifre = v.replaceAll(RegExp(r'[^0-9]'), '');
    if (cifre.startsWith('0039')) {
      cifre = cifre.substring(4);
    } else if (cifre.startsWith('39') && cifre.length > 10) {
      cifre = cifre.substring(2);
    }
    return cifre.isNotEmpty && !cifre.startsWith('3');
  }

  Future<void> _invia() async {
    final importo = double.tryParse(_importo.text.trim().replaceAll('.', '').replaceAll(',', '.')) ?? 0;
    final email = _email.text.trim();
    final telefono = _telefono.text.trim();
    final wa = _canale == 'whatsapp';
    String? errore;
    if (importo <= 0) {
      errore = TestiAdmin.t('manca_importo');
    } else if (!wa && !email.contains('@')) {
      errore = TestiAdmin.t('manca_email');
    } else if (wa && telefono.replaceAll(RegExp(r'[^0-9]'), '').length < 8) {
      errore = TestiAdmin.t('manca_cellulare');
    } else if (wa && _sembraFisso(telefono)) {
      errore = TestiAdmin.t('sembra_fisso');
    }
    setState(() => _errore = errore);
    if (errore != null) return;
    final t = Testi.di(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(TestiAdmin.t(wa ? 'richiesta_domanda_whatsapp' : 'richiesta_domanda_email'), textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla'))),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('invia'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _invio = true);
    final pagante = _pagante;
    final fatt = '${(widget.spedizione['staff'] as Map?)?['fatturazione'] ?? '1'}';
    try {
      final r = await Api.richiestaPagamentoGestionale(_fornitore, {
        'email': email,
        'altre_email': <String>[],
        'telefono': telefono,
        'importo': importo,
        'valuta': 'EUR',
        'lingua': _lingua,
        'metodo_notifica': _canale,
        'note': "Richiesta dall'app dello staff",
        'spedizione_id': widget.spedizioneId,
        'mos': '${widget.spedizioneId}',
        'awb': '${widget.spedizione['awb'] ?? ''}'.trim().isEmpty ? 'N/A' : '${widget.spedizione['awb']}',
        'tipo_fatturazione': fatt == '2' ? 'dest' : 'mitt',
        'societa': '${pagante['societa'] ?? ''}'.trim().isEmpty ? 'N/A' : '${pagante['societa']}',
        'nominativo': '${pagante['contatto'] ?? ''}'.trim().isEmpty ? 'N/A' : '${pagante['contatto']}',
      });
      if (wa) {
        // come consegnaAWhatsApp(): il messaggio pronto o quello del wallet, al numero scritto qui
        var w = (r['whatsapp'] as Map?)?.cast<String, dynamic>();
        final id = r['richiesta_id'] ?? r['nuova_richiesta_id'];
        if ((w == null || w['messaggio'] == null) && id != null) {
          w = await Api.whatsappRichiestaPagamento('${r['fornitore'] ?? r['fornitore_scelto'] ?? _fornitore}',
              int.tryParse('$id') ?? 0, telefono);
        }
        final numero = telefono.replaceAll(RegExp(r'[^0-9]'), '');
        if (w?['messaggio'] != null) {
          await launchUrl(Uri.parse('https://wa.me/$numero?text=${Uri.encodeComponent('${w!['messaggio']}')}'),
              mode: LaunchMode.externalApplication);
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(TestiAdmin.t('richiesta_creata'), textAlign: TextAlign.center)));
      Navigator.pop(context, true);
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? t.errore(e.codice));
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wa = _canale == 'whatsapp';
    final tenue = Stile.grigio;
    Widget titolo(String testo) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 6),
          child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 15)),
        );
    final pagante = _pagante;
    final chi = {for (final x in [pagante['societa'], pagante['contatto']]) '${x ?? ''}'.trim()}
        .where((x) => x.isNotEmpty)
        .join(' · ');
    return Scaffold(
      appBar: barraApp(context, titolo: TestiAdmin.t('richiesta_pagamento')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
          Text('${TestiAdmin.t('occasionale')}${chi.isEmpty ? '' : ' · $chi'}',
              style: TextStyle(color: tenue, fontSize: 13)),
          titolo(TestiAdmin.t('fornitore_pagamento')),
          for (final (codice, nome, nota) in _fornitori)
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: codice,
              groupValue: _fornitore,
              onChanged: (v) => setState(() => _fornitore = v!),
              title: Text(nome, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(TestiAdmin.t(nota), style: TextStyle(color: tenue, fontSize: 12)),
            ),
          titolo(TestiAdmin.t('invia_con')),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'email', label: Text('email'), icon: Icon(Icons.mail_outline)),
              ButtonSegment(value: 'whatsapp', label: Text('WhatsApp'), icon: Icon(Icons.chat_outlined)),
            ],
            selected: {_canale},
            onSelectionChanged: (v) => setState(() => _canale = v.first),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: wa ? _telefono : _email,
            keyboardType: wa ? TextInputType.phone : TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: TestiAdmin.t(wa ? 'cellulare_cliente' : 'email_cliente'),
              prefixIcon: Icon(wa ? Icons.smartphone : Icons.alternate_email),
            ),
            onChanged: (_) => setState(() => _errore = null),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _importo,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: TestiAdmin.t('importo'), prefixText: '€ '),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _lingua,
                decoration: InputDecoration(labelText: TestiAdmin.t('lingua')),
                items: [for (final (c, n) in _lingue) DropdownMenuItem(value: c, child: Text(n))],
                onChanged: (v) => setState(() => _lingua = v ?? 'IT'),
              ),
            ),
          ]),
          if (_errore != null) ...[
            const SizedBox(height: 14),
            Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
          ],
          const SizedBox(height: 22),
          PulsanteInRilievo(
            altezza: 48,
            onPressed: _invio || occupato ? null : () => unTocco(_invia),
            child: _invio || occupato
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(TestiAdmin.t('invia_richiesta')),
          ),
        ]),
      ),
    );
  }
}

