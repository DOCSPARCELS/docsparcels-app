import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../widget/primo_mancante.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/menu_ospite.dart';
import '../widget/sezione_dogana.dart';
import '../widget/spunta_consenso.dart';
import 'pagamento_carta.dart';
import '../widget/gruppo_campi.dart';

/// Nota 434 V28: spedizione senza account. Arriva dal preventivo pubblico (cosa spedisci, colli,
/// tratta e servizio scelto) e chiede mittente e destinatario, ritiro, i dati per ricevuta o
/// fattura e le spunte; poi si paga solo con la carta su myPOS. Sul server e' la stessa
/// «Richiedi spedizione» del sito (/api/richiesta-spedizione), con le regole dell'ospite.
class SchermataSpedizioneOspite extends StatefulWidget {
  const SchermataSpedizioneOspite({
    super.key,
    required this.calcolo,
    required this.tariffa,
    required this.nazioneMitt,
    required this.nazioneDest,
    this.fuoriUe = false,
    this.motivi = const [],
  });

  /// Nota 434 V29: merce fuori UE, servono i dati della dogana
  final bool fuoriUe;
  final List<Map<String, dynamic>> motivi;

  /// Dati con cui il preventivo pubblico ha calcolato il prezzo (tratta, colli, tipologia)
  final Map<String, dynamic> calcolo;

  /// Servizio scelto: nome, totale
  final Map<String, dynamic> tariffa;
  final String nazioneMitt;
  final String nazioneDest;

  @override
  State<SchermataSpedizioneOspite> createState() => _SchermataSpedizioneOspiteState();
}

class _Lato {
  final societa = TextEditingController();
  final contatto = TextEditingController();
  final indirizzo = TextEditingController();
  final cap = TextEditingController();
  final citta = TextEditingController();
  final provincia = TextEditingController();
  final telefono = TextEditingController();
  final email = TextEditingController();

  List<TextEditingController> get tutti => [societa, contatto, indirizzo, cap, citta, provincia, telefono, email];

  void dispose() {
    for (final c in tutti) {
      c.dispose();
    }
  }
}

class _SchermataSpedizioneOspiteState extends State<SchermataSpedizioneOspite> {
  final _mitt = _Lato();
  final _dest = _Lato();
  final _contenuto = TextEditingController();
  final _nome = TextEditingController();
  final _societa = TextEditingController();
  final _codiceFiscale = TextEditingController();
  final _partitaIva = TextEditingController();
  final _sdi = TextEditingController();
  final _pec = TextEditingController();
  final _punto = TextEditingController();
  final _dogana = DatiDogana();
  bool _azienda = false;
  bool _ritiro = false;
  String? _giorno;
  final Map<String, String> _orari = {
    'ritiro_ora_mattino_dalle': '09:00',
    'ritiro_ora_mattino_alle': '13:00',
    'ritiro_ora_pomeriggio_dalle': '14:00',
    'ritiro_ora_pomeriggio_alle': '18:00',
    'ritiro_ora_pronti_dalle': '09:00',
  };
  bool _privacy = false;
  bool _condizioni = false;
  bool _dichiarazione = false;
  Set<String> _mancanti = {};
  String? _errore;
  bool _attesa = false;

  Testi get _t => Testi.di(context);

  @override
  void initState() {
    super.initState();
    final c = widget.calcolo;
    _mitt.cap.text = '${c['mitt_cap'] ?? ''}';
    _mitt.citta.text = '${c['mitt_citta'] ?? ''}';
    _dest.cap.text = '${c['dest_cap'] ?? ''}';
    _dest.citta.text = '${c['dest_citta'] ?? ''}';
    _giorno = _primoGiorno();
  }

  @override
  void dispose() {
    _mitt.dispose();
    _dest.dispose();
    _dogana.dispose();
    for (final c in [_contenuto, _nome, _societa, _codiceFiscale, _partitaIva, _sdi, _pec, _punto]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Primo giorno lavorativo per il ritiro: dalle 11 si parte dal giorno dopo, come nel gestionale
  static String _primoGiorno() {
    var d = DateTime.now();
    if (d.hour >= 11) d = d.add(const Duration(days: 1));
    while (d.weekday > 5) {
      d = d.add(const Duration(days: 1));
    }
    return _iso(d);
  }

  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _dataBreve(String? iso) =>
      iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}.${iso.substring(5, 7)}.${iso.substring(2, 4)}';

  bool _italia(String codice) => const {'IT', 'ITA'}.contains(codice.toUpperCase());

  static final _formaEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Set<String> _controlla() {
    final m = <String>{};
    void vuoto(String chiave, TextEditingController c) {
      if (c.text.trim().isEmpty) m.add(chiave);
    }

    for (final (p, l, codice) in [
      ('mitt', _mitt, '${widget.calcolo['mitt_codice_nazione']}'),
      ('dest', _dest, '${widget.calcolo['dest_codice_nazione']}'),
    ]) {
      vuoto('${p}_contatto', l.contatto);
      vuoto('${p}_indirizzo', l.indirizzo);
      vuoto('${p}_citta', l.citta);
      vuoto('${p}_cap', l.cap);
      vuoto('${p}_telefono', l.telefono);
      if (!_formaEmail.hasMatch(l.email.text.trim())) m.add('${p}_email');
      if (_italia(codice)) vuoto('${p}_provincia', l.provincia);
    }
    vuoto('contenuto', _contenuto);
    if (widget.fuoriUe) m.addAll(_dogana.mancanti());
    if (_azienda) {
      vuoto('societa', _societa);
      vuoto('partita_iva', _partitaIva);
      if (_sdi.text.trim().isEmpty && _pec.text.trim().isEmpty) m.addAll({'sdi', 'pec'});
    } else {
      vuoto('nome', _nome);
    }
    if (_ritiro) {
      if (_giorno == null) m.add('giorno');
      vuoto('punto', _punto);
    }
    if (!_privacy) m.add('privacy');
    if (!_condizioni) m.add('condizioni');
    if (!_dichiarazione) m.add('dichiarazione');
    return m;
  }

  Map<String, dynamic> _richiesta() {
    final c = widget.calcolo;
    String v(TextEditingController x) => x.text.trim();
    Map<String, dynamic> lato(String p, _Lato l) => {
          '${p}_societa': v(l.societa),
          '${p}_contatto': v(l.contatto),
          '${p}_indirizzo': v(l.indirizzo),
          '${p}_cap': v(l.cap),
          '${p}_citta': v(l.citta),
          '${p}_provincia': v(l.provincia).toUpperCase(),
          '${p}_telefono': v(l.telefono),
          '${p}_email': v(l.email).toLowerCase(),
          '${p}_codice_nazione': c['${p}_codice_nazione'],
        };
    return {
      ...lato('mitt', _mitt),
      ...lato('dest', _dest),
      'tipo_richiesta': 'spedizione',
      'servizio': widget.tariffa['nome'],
      'residenziale': c['residenziale'],
      'colli': [
        for (final collo in (c['colli'] as List? ?? []).cast<Map<String, dynamic>>())
          {...collo, 'contenuto': v(_contenuto)}
      ],
      if (_ritiro) ...{
        'ritiro_attivo': true,
        'ritiro_data': _giorno,
        ..._orari,
        'ritiro_punto': v(_punto),
      },
      'metodo_pagamento': 'carta',
      if (widget.fuoriUe) ..._dogana.perServer(),
      'ospite_app': {
        'email': v(_mitt.email).toLowerCase(),
        'telefono': v(_mitt.telefono),
        'tipo': _azienda ? 'azienda' : 'privato',
        'nome': _azienda ? v(_mitt.contatto) : v(_nome),
        'societa': _azienda ? v(_societa) : '',
        'codice_fiscale': v(_codiceFiscale).toUpperCase(),
        'partita_iva': _azienda ? v(_partitaIva) : '',
        'sdi': _azienda ? v(_sdi).toUpperCase() : '',
        'pec': _azienda ? v(_pec).toLowerCase() : '',
        'privacy': _privacy,
        'condizioni': _condizioni,
        'dichiarazione': _dichiarazione,
        'lingua': _t.lingua,
      },
    };
  }

  Future<void> _paga() async {
    FocusScope.of(context).unfocus();
    final mancanti = _controlla();
    setState(() {
      _mancanti = mancanti;
      _errore = mancanti.isEmpty ? null : _t.t('errore_campi_mancanti');
    });
    if (mancanti.isNotEmpty) {
      mostraPrimoMancante(context);
      return;
    }
    setState(() => _attesa = true);
    try {
      final r = await Api.richiestaOspite(_richiesta(), _t.lingua);
      if (!mounted) return;
      final numero = '${r['riferimento'] ?? ''}';
      final pagamento = (r['pagamento'] as Map?)?.cast<String, dynamic>();
      final url = pagamento?['url'];
      if (url == null) {
        setState(() => _errore = '${pagamento?['errore'] ?? _t.errore('generico')}');
        return;
      }
      setState(() => _attesa = false);
      final esito = await SchermataPagamentoCarta.apri(context, '$url');
      if (!mounted) return;
      if (esito == EsitoCarta.riuscito) {
        await _fatto(numero);
      } else {
        setState(() => _errore = _t.t('ospite_non_pagata'));
      }
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? _t.errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Pagamento riuscito: conferma e proposta facoltativa dell'account
  Future<void> _fatto(String numero) async {
    final t = _t;
    final scelta = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        icon: const Icon(Icons.check_circle, color: Stile.verde, size: 48),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.t('ospite_pagata').replaceAll('{n}', numero), textAlign: TextAlign.center),
          const SizedBox(height: 14),
          Text(t.t('proponi_account'), textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio)),
        ]),
        actions: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ElevatedButton(onPressed: () => Navigator.pop(c, 'account'), child: Text(t.t('crea_account'))),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => Navigator.pop(c, 'no'), child: Text(t.t('no_grazie'))),
          ]),
        ],
      ),
    );
    if (!mounted) return;
    // All'ingresso c'e' «Accedi o crea il tuo account» (Google, Apple, email)
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (scelta == 'account') richiestaCreaAccount.value = DateTime.now();
  }

  // ------------------------------------------------------------------ grafica

  InputDecoration _decorazione(String etichetta, String chiave) => InputDecoration(
        labelText: etichetta,
        isDense: true,
        errorText: _mancanti.contains(chiave) ? '' : null,
        errorStyle: const TextStyle(height: 0, fontSize: 0),
      );

  Widget _campo(TextEditingController c, String etichetta, String chiave,
          {TextInputType? tastiera, int? massimo, bool maiuscole = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: tastiera,
          maxLength: massimo,
          textCapitalization: maiuscole ? TextCapitalization.characters : TextCapitalization.none,
          onChanged: (_) {
            if (_mancanti.contains(chiave)) setState(() => _mancanti.remove(chiave));
          },
          decoration: _decorazione(etichetta, chiave).copyWith(counterText: ''),
        ),
      );

  Widget _titolo(String testo) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600, fontSize: 15)),
      );

  Widget _lato(String p, _Lato l, String titolo, String nazione, bool italia) {
    final t = _t;
    return GruppoCampi(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _titolo(titolo),
        _campo(l.contatto, '${t.t('nome')} ${t.t('cognome').toLowerCase()}', '${p}_contatto'),
        _campo(l.societa, '${t.t('societa')} (${t.t('facoltativo')})', '${p}_societa'),
        // nota 434 V29: Nazione, Indirizzo, Citta', CAP e Provincia sulla stessa riga, Telefono
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InputDecorator(
            decoration: InputDecoration(labelText: t.t('nazione'), isDense: true),
            child: Text(nazione),
          ),
        ),
        _campo(l.indirizzo, t.t('indirizzo'), '${p}_indirizzo'),
        _campo(l.citta, t.t('citta'), '${p}_citta'),
        Row(children: [
          Expanded(child: _campo(l.cap, t.t('cap'), '${p}_cap')),
          if (italia) ...[
            const SizedBox(width: 8),
            Expanded(child: _campo(l.provincia, t.t('provincia'), '${p}_provincia', massimo: 2, maiuscole: true)),
          ],
        ]),
        _campo(l.telefono, t.t('telefono'), '${p}_telefono', tastiera: TextInputType.phone),
        _campo(l.email, t.t('email_campo'), '${p}_email', tastiera: TextInputType.emailAddress),
      ]),
    );
  }

  Future<void> _scegliGiorno() async {
    final primo = DateTime.parse(_primoGiorno());
    final scelto = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_giorno ?? '') ?? primo,
      firstDate: primo,
      lastDate: primo.add(const Duration(days: 60)),
      selectableDayPredicate: (d) => d.weekday <= 5,
    );
    if (scelto == null) return;
    setState(() {
      _giorno = _iso(scelto);
      _mancanti.remove('giorno');
    });
  }

  Future<void> _scegliOra(String chiave) async {
    final parti = (_orari[chiave] ?? '09:00').split(':');
    final scelta = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parti[0]), minute: int.parse(parti[1])),
      builder: (c, figlio) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: figlio!),
    );
    if (scelta == null) return;
    setState(() =>
        _orari[chiave] = '${scelta.hour.toString().padLeft(2, '0')}:${scelta.minute.toString().padLeft(2, '0')}');
  }

  Widget _ora(String etichetta, String chiave) => Expanded(
        child: InkWell(
          onTap: () => _scegliOra(chiave),
          child: InputDecorator(
            decoration: InputDecoration(labelText: etichetta, isDense: true),
            child: Text(_orari[chiave] ?? ''),
          ),
        ),
      );

  Widget _sceltaSiNo(bool valore, ValueChanged<bool> cambia, String si, String no) => Row(children: [
        for (final (v, testo) in [(true, si), (false, no)]) ...[
          Expanded(
            child: valore == v
                ? ElevatedButton(onPressed: () => cambia(v), child: Text(testo))
                : OutlinedButton(onPressed: () => cambia(v), child: Text(testo)),
          ),
          if (v) const SizedBox(width: 10),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final c = widget.calcolo;
    final colli = (c['colli'] as List? ?? []);
    final totale = (widget.tariffa['totale'] as num?)?.toStringAsFixed(2).replaceAll('.', ',') ?? '';
    return Scaffold(
      appBar: barraApp(context, titolo: t.t('ospite_titolo')),
      bottomNavigationBar: const MenuOspite(attiva: 0),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _lato('mitt', _mitt, t.t('mittente'), widget.nazioneMitt, _italia('${c['mitt_codice_nazione']}')),
              const SizedBox(height: 12),
              _lato('dest', _dest, t.t('destinatario'), widget.nazioneDest, _italia('${c['dest_codice_nazione']}')),
              const SizedBox(height: 12),
              GruppoCampi(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _titolo(t.t('contenuto')),
                  _campo(_contenuto, t.t('contenuto_cosa'), 'contenuto'),
                ]),
              ),
              if (widget.fuoriUe) ...[
                const SizedBox(height: 12),
                SezioneDogana(dati: _dogana, motivi: widget.motivi, mancanti: _mancanti, cambiato: () => setState(() {})),
              ],
              const SizedBox(height: 12),
              GruppoCampi(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _titolo(t.t('ritiro_domicilio')),
                  _sceltaSiNo(_ritiro, (v) => setState(() => _ritiro = v), t.t('si'), t.t('no')),
                  if (_ritiro) ...[
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _scegliGiorno,
                      child: InputDecorator(
                        decoration: _decorazione(t.t('giorno_ritiro'), 'giorno')
                            .copyWith(suffixIcon: const Icon(Icons.calendar_today, size: 18)),
                        child: Text(_dataBreve(_giorno)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      _ora(t.t('mattino_dalle'), 'ritiro_ora_mattino_dalle'),
                      const SizedBox(width: 8),
                      _ora(t.t('alle'), 'ritiro_ora_mattino_alle'),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      _ora(t.t('pomeriggio_dalle'), 'ritiro_ora_pomeriggio_dalle'),
                      const SizedBox(width: 8),
                      _ora(t.t('alle'), 'ritiro_ora_pomeriggio_alle'),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [_ora(t.t('pronti_dalle'), 'ritiro_ora_pronti_dalle'), const Spacer()]),
                    const SizedBox(height: 12),
                    _campo(_punto, t.t('punto_ritiro'), 'punto', massimo: 25),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              GruppoCampi(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _titolo(t.t('riepilogo')),
                  _riga(t.t('servizio'), '${widget.tariffa['nome'] ?? ''}'),
                  _riga(t.t('mittente'), '${c['mitt_citta'] ?? ''} · ${widget.nazioneMitt}'),
                  _riga(t.t('destinatario'), '${c['dest_citta'] ?? ''} · ${widget.nazioneDest}'),
                  _riga(t.t('colli'), '${colli.length}'),
                  _riga(t.t('ritiro'), _ritiro ? _dataBreve(_giorno) : t.t('no')),
                  const Divider(),
                  _riga(t.t('totale'), '€ $totale', forte: true),
                ]),
              ),
              const SizedBox(height: 12),
              GruppoCampi(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _titolo(t.t('i_tuoi_dati')),
                  Text(t.t('i_tuoi_dati_testo'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
                  const SizedBox(height: 10),
                  _sceltaSiNo(!_azienda, (v) => setState(() => _azienda = !v), t.t('privato'), t.t('azienda')),
                  const SizedBox(height: 12),
                  if (_azienda) ...[
                    _campo(_societa, t.t('societa'), 'societa'),
                    _campo(_partitaIva, t.t('partita_iva'), 'partita_iva'),
                    _campo(_codiceFiscale, '${t.t('codice_fiscale')} (${t.t('facoltativo')})', 'codice_fiscale',
                        maiuscole: true),
                    Row(children: [
                      Expanded(child: _campo(_sdi, t.t('codice_sdi'), 'sdi', massimo: 7, maiuscole: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _campo(_pec, 'PEC', 'pec', tastiera: TextInputType.emailAddress)),
                    ]),
                  ] else ...[
                    _campo(_nome, '${t.t('nome')} ${t.t('cognome').toLowerCase()}', 'nome'),
                    _campo(_codiceFiscale, '${t.t('codice_fiscale')} (${t.t('facoltativo')})', 'codice_fiscale',
                        maiuscole: true),
                  ],
                  SpuntaConsenso(
                    valore: _privacy,
                    testo: t.t('accetto_privacy'),
                    indirizzo: indirizzoPrivacy,
                    errore: _mancanti.contains('privacy'),
                    onChanged: (v) => setState(() {
                      _privacy = v;
                      _mancanti.remove('privacy');
                    }),
                  ),
                  SpuntaConsenso(
                    valore: _condizioni,
                    testo: t.t('accetto_condizioni'),
                    indirizzo: indirizzoCondizioni,
                    errore: _mancanti.contains('condizioni'),
                    onChanged: (v) => setState(() {
                      _condizioni = v;
                      _mancanti.remove('condizioni');
                    }),
                  ),
                  SpuntaConsenso(
                    valore: _dichiarazione,
                    testo: t.t('dichiaro_contenuto'),
                    errore: _mancanti.contains('dichiarazione'),
                    onChanged: (v) => setState(() {
                      _dichiarazione = v;
                      _mancanti.remove('dichiarazione');
                    }),
                  ),
                ]),
              ),
              if (_errore != null) ...[
                const SizedBox(height: 12),
                Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: _attesa ? null : _paga,
                icon: _attesa
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.credit_card),
                label: Text('${t.t('paga_con_carta')} · € $totale', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 8),
              Text(t.t('ospite_solo_carta'), textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _riga(String etichetta, String valore, {bool forte = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(etichetta, style: TextStyle(color: Stile.grigio, fontSize: 13))),
          Flexible(
            child: Text(valore,
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: context.colori.testo, fontSize: forte ? 16 : 13, fontWeight: forte ? FontWeight.w700 : FontWeight.w500)),
          ),
        ]),
      );
}

/// Dopo la spedizione da ospite, «Crea l'account» riporta all'ingresso: l'ingresso lo ascolta
/// e apre il riquadro dell'accesso (Google, Apple o email).
final richiestaCreaAccount = ValueNotifier<DateTime?>(null);
