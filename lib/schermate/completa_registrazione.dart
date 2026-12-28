import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../widget/un_tocco.dart';
import '../widget/accordo_cap_citta.dart';
import '../widget/primo_mancante.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/scelta_nazione.dart';
import '../widget/spunta_consenso.dart';
import '../widget/gruppo_campi.dart';
import '../widget/indirizzo_google.dart';
import '../widget/avviso_cap.dart';

/// Nota 434 V28: primo accesso con Google o Apple di chi non e' ancora cliente. L'account e'
/// gia' stato creato dal server in attesa dell'approvazione di Luca (come la registrazione del
/// sito); qui si chiedono solo i dati mancanti. Ritorna true se inviati.
/// Nota 434 V30: senza [gettone] e' la registrazione fatta tutta nell'app (con l'email): sul
/// server la stessa registrazione della pagina «Richiedi l'accesso» del sito.
class SchermataCompletaRegistrazione extends StatefulWidget {
  const SchermataCompletaRegistrazione({super.key, this.gettone, this.nome = '', this.cognome = ''});

  final String? gettone;
  final String nome;
  final String cognome;

  @override
  State<SchermataCompletaRegistrazione> createState() => _SchermataCompletaRegistrazioneState();
}

class _SchermataCompletaRegistrazioneState extends State<SchermataCompletaRegistrazione> with UnTocco<SchermataCompletaRegistrazione> {
  late final _nome = TextEditingController(text: widget.nome);
  late final _cognome = TextEditingController(text: widget.cognome);
  final _email = TextEditingController();
  final _telefono = TextEditingController();
  final _indirizzo = TextEditingController();
  final _cap = TextEditingController();
  final _citta = TextEditingController();
  final _provincia = TextEditingController();
  final _societa = TextEditingController();
  final _codiceFiscale = TextEditingController();
  final _partitaIva = TextEditingController();
  final _sdi = TextEditingController();
  final _pec = TextEditingController();
  List<Map<String, dynamic>> _nazioni = [];
  Map<String, dynamic>? _nazione;
  bool _azienda = false;
  bool _privacy = false;
  bool _condizioni = false;
  Set<String> _mancanti = {};
  String? _errore;
  bool _attesa = false;

  Testi get _t => Testi.di(context);

  bool get _registrazione => widget.gettone == null;

  List<TextEditingController> get _campi => [
        _nome, _cognome, _email, _telefono, _indirizzo, _cap, _citta, _provincia, _societa, _codiceFiscale, _partitaIva, _sdi, _pec
      ];

  @override
  void initState() {
    super.initState();
    Api.nazioni(pubblico: true).then((n) {
      if (!mounted) return;
      setState(() {
        _nazioni = n;
        _nazione = n.where((x) => '${x['codice']}'.toUpperCase() == 'IT').firstOrNull;
      });
    }).catchError((_) {});
  }

  /// Nota 550 V2: CAP e citta' d'accordo anche nella registrazione
  late final _accordo = AccordoCapCitta(
      cap: _cap,
      citta: _citta,
      provincia: _provincia,
      pubblico: true,
      nazione: () => '${_nazione?['codice'] ?? ''}',
      testoNonTrovato: () => Testi.di(context).t('cap_non_trovato'), // nota 725 V5
      sbagliati: (messaggio, campo) => setState(() {
            _mancanti = {campo};
            _errore = messaggio;
          }));

  @override
  void dispose() {
    _accordo.dispose();
    for (final c in _campi) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _italia => '${_nazione?['codice'] ?? ''}'.toUpperCase() == 'IT';

  // nota 434 V50 V56 (Apple 5.1.1): obbligatoria solo l'email, piu' i consensi; gli altri dati
  // sono facoltativi (indirizzo, citta' e CAP si chiedono nella spedizione)
  Set<String> _controlla() {
    final m = <String>{};
    if (_registrazione && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) m.add('email');
    if (!_privacy) m.add('privacy');
    if (!_condizioni) m.add('condizioni');
    return m;
  }

  Future<void> _invia() async {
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
    if (!await _accordo.controlla()) {
      if (mounted) mostraPrimoMancante(context);
      return;
    }
    if (!mounted) return;
    setState(() => _attesa = true);
    String v(TextEditingController c) => c.text.trim();
    try {
      final Map<String, dynamic> dati = {
        if (_registrazione) 'email': v(_email).toLowerCase() else 'gettone': widget.gettone,
        'nome': v(_nome),
        'cognome': v(_cognome),
        'telefono': v(_telefono),
        'indirizzo': v(_indirizzo),
        'cap': v(_cap),
        'citta': v(_citta),
        'provincia': v(_provincia).toUpperCase(),
        'codice_nazione': '${_nazione?['codice'] ?? ''}',
        'tipo': _azienda ? 'azienda' : 'privato',
        'societa': _azienda ? v(_societa) : '',
        'codice_fiscale': v(_codiceFiscale).toUpperCase(),
        'partita_iva': _azienda ? v(_partitaIva) : '',
        'sdi': _azienda ? v(_sdi).toUpperCase() : '',
        'pec': _azienda ? v(_pec).toLowerCase() : '',
        'privacy': _privacy,
        'condizioni': _condizioni,
        'lingua': _t.lingua,
      };
      final messaggio = _registrazione ? await Api.registrati(dati) : await Api.completaRegistrazione(dati);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          icon: const Icon(Icons.hourglass_top, color: Stile.verde, size: 48),
          content: Text(messaggio.isEmpty ? _t.t('errore_in_attesa_approvazione') : messaggio, textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('ok')))],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ErroreApi catch (e) {
      // nota 478 V3: «gia' in attesa» nella lingua dell'app
      if (mounted) setState(() => _errore = e.codice == 'gia_in_attesa' ? _t.errore(e.codice) : (e.messaggio ?? _t.errore(e.codice)));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  InputDecoration _decorazione(String etichetta, String chiave) => InputDecoration(
        labelText: etichetta,
        isDense: true,
        errorText: _mancanti.contains(chiave) ? '' : null,
        errorStyle: const TextStyle(height: 0, fontSize: 0),
      );

  Widget _campo(TextEditingController c, String etichetta, String chiave,
          {TextInputType? tastiera, int? massimo, bool maiuscole = false, FocusNode? focus, VoidCallback? cambiato}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          focusNode: focus,
          keyboardType: tastiera,
          maxLength: massimo,
          textCapitalization: maiuscole ? TextCapitalization.characters : TextCapitalization.none,
          onChanged: (_) {
            // nota 725 V2: corretto l'ultimo campo rosso, sparisce anche il messaggio
            if (_mancanti.contains(chiave)) {
              setState(() {
                _mancanti.remove(chiave);
                if (_mancanti.isEmpty) _errore = null;
              });
            }
            cambiato?.call();
          },
          decoration: _decorazione(etichetta, chiave).copyWith(counterText: ''),
        ),
      );

  Widget _sceltaTipo() => Row(children: [
        for (final (azienda, testo) in [(false, _t.t('privato')), (true, _t.t('azienda'))]) ...[
          Expanded(
            child: _azienda == azienda
                ? ElevatedButton(onPressed: () => setState(() => _azienda = azienda), child: Text(testo))
                : OutlinedButton(onPressed: () => setState(() => _azienda = azienda), child: Text(testo)),
          ),
          if (!azienda) const SizedBox(width: 10),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      appBar: barraApp(context, titolo: t.t(_registrazione ? 'registrati' : 'completa_dati_titolo')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t.t(_registrazione ? 'registrazione_testo' : 'completa_dati_testo'),
                  textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio)),
              const SizedBox(height: 14),
              GruppoCampi(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: _campo(_nome, t.t('nome'), 'nome')),
                    const SizedBox(width: 8),
                    Expanded(child: _campo(_cognome, t.t('cognome'), 'cognome')),
                  ]),
                  if (_registrazione) _campo(_email, t.t('email_campo'), 'email', tastiera: TextInputType.emailAddress),
                  // nota 434 V29: Nazione, Indirizzo, Citta', CAP e Provincia sulla stessa riga
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () async {
                        final scelta = await SceltaNazione.apri(context, _nazioni);
                        if (scelta != null) setState(() => _nazione = scelta);
                      },
                      child: InputDecorator(
                        decoration: _decorazione(t.t('nazione'), 'nazione'),
                        child: Text('${_nazione?['nome'] ?? ''}'),
                      ),
                    ),
                  ),
                  // nota 434 V30: suggerimenti di Google anche senza account
                  IndirizzoGoogle(
                    controller: _indirizzo,
                    codiceNazione: '${_nazione?['codice'] ?? ''}',
                    citta: _citta,
                    pubblico: true,
                    campo: (controller, focus) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        controller: controller,
                        focusNode: focus,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (_) {
                          if (_mancanti.contains('indirizzo')) setState(() => _mancanti.remove('indirizzo'));
                        },
                        decoration: _decorazione(t.t('indirizzo'), 'indirizzo'),
                      ),
                    ),
                    scelto: (d) => setState(() {
                      String x(String k) => '${d[k] ?? ''}'.trim();
                      if (x('indirizzo').isNotEmpty) _indirizzo.text = x('indirizzo');
                      if (x('citta').isNotEmpty) _citta.text = x('citta');
                      if (x('cap').isNotEmpty) _cap.text = x('cap');
                      final prov = x('provincia');
                      _provincia.text = prov.length > 3 ? '' : prov.toUpperCase();
                      _mancanti.removeAll({'indirizzo', 'citta', 'cap', 'provincia'});
                    }),
                  ),
                  IndirizzoGoogle(
                    controller: _citta,
                    codiceNazione: '${_nazione?['codice'] ?? ''}',
                    localita: true,
                    pubblico: true,
                    cap: _accordo.capFiltro,
                    campo: (controller, focus) => _campo(controller, t.t('citta'), 'citta', focus: focus),
                    scelto: (d) => setState(() {
                      _mancanti.removeAll({'citta', 'cap', 'provincia'});
                      _accordo.scelta(d, daCitta: true);
                    }),
                  ),
                  Row(children: [
                    Expanded(
                      child: IndirizzoGoogle(
                        controller: _cap,
                        codiceNazione: '${_nazione?['codice'] ?? ''}',
                        localita: true,
                        pubblico: true,
                        campo: (controller, focus) =>
                            AvvisoCap(avviso: _accordo.avviso, child: _campo(controller, t.t('cap'), 'cap', focus: focus, cambiato: _accordo.capScritto)),
                        scelto: (d) => setState(() {
                          _mancanti.removeAll({'citta', 'cap', 'provincia'});
                          _accordo.scelta(d, daCitta: false);
                        }),
                      ),
                    ),
                    if (_italia) ...[
                      const SizedBox(width: 8),
                      Expanded(child: _campo(_provincia, t.t('provincia'), 'provincia', massimo: 2, maiuscole: true)),
                    ],
                  ]),
                  AvvisoCapScritta(avviso: _accordo.avviso), // nota 725 V3
                  _campo(_telefono, t.t('telefono'), 'telefono', tastiera: TextInputType.phone),
                  _sceltaTipo(),
                  const SizedBox(height: 12),
                  if (_azienda) ...[
                    _campo(_societa, t.t('societa'), 'societa'),
                    _campo(_partitaIva, t.t('partita_iva'), 'partita_iva'),
                    Row(children: [
                      Expanded(child: _campo(_sdi, '${t.t('codice_sdi')} (${t.t('facoltativo')})', 'sdi', massimo: 7, maiuscole: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _campo(_pec, 'PEC (${t.t('facoltativo')})', 'pec', tastiera: TextInputType.emailAddress)),
                    ]),
                  ] else
                    _campo(_codiceFiscale, t.t('codice_fiscale'), 'codice_fiscale', maiuscole: true),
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
                ]),
              ),
              if (_errore != null) ...[
                const SizedBox(height: 12),
                Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                onPressed: _attesa || occupato ? null : () => unTocco(_invia),
                child: _attesa || occupato
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(t.t('invia'), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
