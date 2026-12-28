import 'package:flutter/material.dart';

import '../admin/per_cliente.dart' show SchermataSceltaCliente;
import '../admin/testi_admin.dart';
import '../servizi/api.dart';
import '../widget/un_tocco.dart';
import '../widget/primo_mancante.dart';
import '../stile.dart';
import '../widget/calendario_ritiro.dart';
import '../testi.dart';
import '../widget/avvisi_ritiro.dart';
import '../widget/barra.dart';
import '../widget/accordo_cap_citta.dart';
import '../widget/campo_cap.dart';
import '../widget/indirizzo_google.dart';
import '../widget/pulisci_campi.dart';
import '../widget/scelta_nazione.dart';
import 'entrata.dart';
import 'nuova_spedizione.dart' show SceltaRubrica, SchermataNuovaSpedizione;
import '../widget/avviso_cap.dart';

/// Prenota ritiro (nota 373 V18): la stessa richiesta della pagina «Nuovo ritiro» del sito
/// (POST /cliente/api/ritiri). Indirizzo dall'anagrafica del cliente, corriere, giorno,
/// orari, punto di ritiro e colli. Il ritiro nasce «Da prenotare» (o si prenota da solo
/// se il cliente ha l'autoritiro, come sul sito).
class SchermataPrenotaRitiro extends StatefulWidget {
  const SchermataPrenotaRitiro({super.key, this.vettoriStaff});

  /// Nota 645: aperta dalla sezione Ritiri dello staff (per il cliente scelto in [Api.perCliente]).
  /// I corrieri sono quelli del form del ritiro del gestionale e il ritiro nasce «Da prenotare»
  final List<String>? vettoriStaff;

  @override
  State<SchermataPrenotaRitiro> createState() => _SchermataPrenotaRitiroState();
}

class _Collo {
  int? tipologia;
  int? imballaggio;
  final peso = TextEditingController();
  final lunghezza = TextEditingController();
  final larghezza = TextEditingController();
  final altezza = TextEditingController();

  List<TextEditingController> get campi => [peso, lunghezza, larghezza, altezza];

  void dispose() {
    for (final c in campi) {
      c.dispose();
    }
  }
}

class _SchermataPrenotaRitiroState extends State<SchermataPrenotaRitiro> with UnTocco<SchermataPrenotaRitiro> {
  bool _attesa = true;
  bool _invio = false;
  String? _errore;
  Set<String> _mancanti = {};

  List<Map<String, dynamic>> _nazioni = [];
  List<Map<String, dynamic>> _tipologie = [];
  List<Map<String, dynamic>> _imballaggi = [];
  List<String> _vettori = [];
  String? _primoGiorno;
  // Nota 436 V5: festivi (AAAA-MM-GG) che il giorno del ritiro non puo' avere, dal server
  Set<String> _festivi = {};
  String? _ultimoGiorno; // nota 648 V3: ultimo giorno prenotabile, dal server

  final _societa = TextEditingController();
  final _contatto = TextEditingController();
  final _indirizzo = TextEditingController();
  final _cap = TextEditingController();
  final _citta = TextEditingController();
  final _provincia = TextEditingController();
  final _telefono = TextEditingController();
  final _email = TextEditingController();
  Map<String, dynamic>? _nazione;

  String? _vettore;
  String? _giorno;
  final Map<String, String> _orari = {
    'ritiro_ora_mattino_dalle': '09:00',
    'ritiro_ora_mattino_alle': '13:00',
    'ritiro_ora_pomeriggio_dalle': '14:00',
    'ritiro_ora_pomeriggio_alle': '18:00',
    'ritiro_ora_pronti_dalle': '09:00',
  };
  final _punto = TextEditingController();
  final _note = TextEditingController();
  final List<_Collo> _colli = [_Collo()];

  /// Nota 373 V23: rubrica per «Dove ritiriamo», letta alla prima apertura
  List<Map<String, dynamic>>? _rubrica;
  static const _campiLuogo = {'contatto', 'indirizzo', 'cap', 'citta', 'provincia', 'telefono', 'email', 'nazione'};

  Map<String, TextEditingController> get _luogo => {
        'societa': _societa,
        'contatto': _contatto,
        'indirizzo': _indirizzo,
        'cap': _cap,
        'citta': _citta,
        'provincia': _provincia,
        'telefono': _telefono,
        'email': _email,
      };

  Future<void> _scegliDaRubrica() async {
    final t = _t;
    if (_rubrica == null) {
      try {
        _rubrica = await Api.rubrica();
      } on ErroreApi catch (e) {
        if (mounted) setState(() => _errore = t.errore(e.codice));
        return;
      }
      if (!mounted) return;
    }
    final scelto = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colori.fondo,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (_) => SceltaRubrica(voci: _rubrica!, testi: t),
    );
    if (scelto == null || !mounted) return;
    final dati = SchermataNuovaSpedizione.campiDaRubrica(scelto);
    final codice = '${scelto['codice_nazione_op'] ?? ''}'.trim().toUpperCase();
    setState(() {
      _luogo.forEach((chiave, campo) => campo.text = '${dati[chiave] ?? ''}'.trim());
      _email.text = _email.text.toLowerCase();
      _nazione = _nazioni.where((n) => '${n['codice']}'.toUpperCase() == codice).firstOrNull ?? _nazione;
      // come in Nuova spedizione: quello che manca al contatto si vede subito in rosso
      _mancanti = _controlla().intersection(_campiLuogo);
      _errore = null;
    });
  }

  void _pulisci() => setState(() {
        for (final campo in _luogo.values) {
          campo.clear();
        }
        _mancanti = {};
        _errore = null;
      });

  Testi get _t => Testi.di(context);

  @override
  void initState() {
    super.initState();
    _carica();
  }

  /// Nota 550 V2: CAP e citta' d'accordo anche nel ritiro
  late final _accordo = AccordoCapCitta(
      cap: _cap,
      citta: _citta,
      provincia: _provincia,
      nazione: () => '${_nazione?['codice'] ?? ''}',
      testoNonTrovato: () => Testi.di(context).t('cap_non_trovato'), // nota 725 V5
      sbagliati: (messaggio, campo) => setState(() {
            _mancanti = {campo};
            _errore = messaggio;
          }));

  @override
  void dispose() {
    _accordo.dispose();
    for (final c in [_societa, _contatto, _indirizzo, _cap, _citta, _provincia, _telefono, _email, _punto, _note]) {
      c.dispose();
    }
    for (final c in _colli) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _carica() async {
    try {
      final r = await Future.wait([Api.datiNuovaSpedizione(), Api.nazioni()]);
      if (!mounted) return;
      final dati = r[0] as Map<String, dynamic>;
      _nazioni = r[1] as List<Map<String, dynamic>>;
      _tipologie = ((dati['tipologie'] as List?) ?? []).cast<Map<String, dynamic>>();
      _imballaggi = ((dati['imballaggi'] as List?) ?? []).cast<Map<String, dynamic>>();
      _vettori = widget.vettoriStaff ?? ((dati['vettori_ritiro'] as List?) ?? []).map((v) => '$v').toList();
      _primoGiorno = '${dati['prima_data_spedizione'] ?? ''}';
      _ultimoGiorno = '${dati['ultima_data_ritiro'] ?? ''}';
      _festivi = ((dati['festivi'] as List?) ?? []).map((g) => '$g').toSet();
      _giorno = _primoGiorno!.isEmpty ? null : _primoGiorno;
      String v(dynamic x) => x == null ? '' : '$x'.trim();
      final m = (dati['mittente'] as Map?)?.cast<String, dynamic>() ?? {};
      _societa.text = v(m['societa']);
      _contatto.text = v(m['contatto']);
      _indirizzo.text = v(m['indirizzo']);
      _cap.text = v(m['cap']);
      _citta.text = v(m['citta']);
      _provincia.text = v(m['provincia']);
      _telefono.text = v(m['telefono']);
      _email.text = v(m['email']).toLowerCase();
      final codice = v(m['codice_nazione']).toUpperCase();
      _nazione = _nazioni.where((n) => '${n['codice']}'.toUpperCase() == (codice.isEmpty ? 'IT' : codice)).firstOrNull;
      // orari e punto abituali della scheda del cliente
      final abituale = (dati['ritiro_abituale'] as Map?)?.cast<String, dynamic>() ?? {};
      for (final chiave in _orari.keys.toList()) {
        final ora = v(abituale[chiave]);
        if (RegExp(r'^\d{2}:\d{2}').hasMatch(ora)) _orari[chiave] = ora.substring(0, 5);
      }
      _punto.text = v(abituale['ritiro_punto']);
      _colli.first.tipologia = _tipologie.where((x) => x['tipo_spedizione'] != 'DOCS').firstOrNull?['id'] as int?;
      _colli.first.imballaggio =
          _imballaggi.where((x) => x['id'] != 1).firstOrNull?['id'] as int? ?? _imballaggi.firstOrNull?['id'] as int?;
      setState(() => _attesa = false);
    } on ErroreApi catch (e) {
      if (e.codice == 'chiave_non_valida') {
        await Api.esci();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
        return;
      }
      if (mounted) {
        setState(() {
          _attesa = false;
          _errore = e.messaggio ?? _t.errore(e.codice);
        });
      }
    }
  }

  static num _numero(TextEditingController c) => num.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  Set<String> _controlla() {
    final m = <String>{};
    void vuoto(String chiave, TextEditingController c) {
      if (c.text.trim().isEmpty) m.add(chiave);
    }

    // Nota 434 V24: la regola unica del gestionale (completezza_spedizione_service.campi_mancanti):
    // societa', nome, nazione, indirizzo, citta', telefono, email valida, CAP dove serve, provincia in Italia
    vuoto('societa', _societa);
    vuoto('contatto', _contatto);
    vuoto('indirizzo', _indirizzo);
    vuoto('citta', _citta);
    vuoto('telefono', _telefono);
    vuoto('email', _email);
    if (_email.text.trim().isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) m.add('email');
    if (_nazione == null) m.add('nazione');
    if (_nazione?['cap_obbligatorio'] != false) vuoto('cap', _cap);
    if (const {'IT', 'ITA'}.contains('${_nazione?['codice'] ?? ''}'.toUpperCase()) ||
        const {'italia', 'italy'}.contains('${_nazione?['nome'] ?? ''}'.toLowerCase())) {
      vuoto('provincia', _provincia);
    }
    if (_vettore == null) m.add('vettore');
    if (_giorno == null) m.add('giorno');
    vuoto('punto', _punto);
    for (var i = 0; i < _colli.length; i++) {
      final c = _colli[i];
      if (c.tipologia == null) m.add('tipologia_$i');
      if (c.imballaggio == null) m.add('imballaggio_$i');
      for (final (nome, campo) in [('peso', c.peso), ('lung', c.lunghezza), ('larg', c.larghezza), ('alt', c.altezza)]) {
        if (_numero(campo) <= 0) m.add('${nome}_$i');
      }
    }
    return m;
  }

  Future<void> _invia() async {
    final t = _t;
    FocusScope.of(context).unfocus();
    final mancanti = _controlla();
    if (mancanti.isNotEmpty) {
      setState(() {
        _mancanti = mancanti;
        _errore = t.t('errore_campi_mancanti');
      });
      mostraPrimoMancante(context);
      return;
    }
    if (!await _accordo.controlla()) {
      if (mounted) mostraPrimoMancante(context);
      return;
    }
    if (!mounted) return;
    // nota 434 V27: con UPS (oggi non si puo' scegliere) lo stesso avviso del ritiro a pagamento;
    // con «Annulla» il ritiro nasce «Da prenotare», senza prenotazione
    // nota 645: lo staff qui lo salva soltanto, l'avviso UPS arriva con «Prenota»
    final staff = widget.vettoriStaff != null;
    final confermaUps = _vettore == 'UPS' && !staff ? await confermaRitiroUps(context) : true;
    if (!mounted) return;
    setState(() {
      _invio = true;
      _errore = null;
    });
    try {
      final r = await (staff ? Api.nuovoRitiroStaff : Api.prenotaRitiro)({
        if (staff) 'codice_cliente': Api.perCliente == SchermataSceltaCliente.codiceOccasionale ? '' : Api.perCliente,
        'conferma_ups': confermaUps,
        'mitt_societa': _societa.text.trim(),
        'mitt_contatto': _contatto.text.trim(),
        'mitt_indirizzo': _indirizzo.text.trim(),
        'mitt_cap': _cap.text.trim(),
        'mitt_citta': _citta.text.trim(),
        'mitt_provincia': _provincia.text.trim().toUpperCase(),
        'mitt_nazione': _nazione?['nome'],
        'mitt_codice_nazione': _nazione?['codice'],
        'mitt_telefono': _telefono.text.trim(),
        'mitt_email': _email.text.trim().toLowerCase(),
        'vettore': _vettore,
        'ritiro_attivo': true,
        'ritiro_data': _giorno,
        ..._orari,
        'ritiro_punto': _punto.text.trim(),
        'ritiro_istruzioni_note': _note.text.trim(),
        'colli': [
          for (final c in _colli)
            {
              'tipologia': c.tipologia,
              'imballaggio': c.imballaggio,
              'peso': _numero(c.peso),
              'lunghezza': _numero(c.lunghezza),
              'larghezza': _numero(c.larghezza),
              'altezza': _numero(c.altezza),
            }
        ],
      });
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          icon: const Icon(Icons.check_circle, color: Stile.verde, size: 48),
          content: Text('${r['messaggio'] ?? t.t('ritiro_richiesto')}', textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(t.t('ok')))],
        ),
      );
      // Nota 373 V23: si torna da dove si era partiti (home o elenco dei ritiri)
      if (mounted) Navigator.of(context).pop();
    } on ErroreApi catch (e) {
      if (mounted) {
        setState(() => _errore =
            e.corpo?['duplicato'] == true ? t.t('ritiro_duplicato') : (e.messaggio ?? t.errore(e.codice)));
      }
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }

  // ------------------------------------------------------------------ interfaccia

  InputDecoration _decorazione(String etichetta, String campo) => InputDecoration(
        labelText: etichetta,
        isDense: true,
        enabledBorder: _mancanti.contains(campo)
            ? const OutlineInputBorder(borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.rosso, width: 2))
            : null,
      );

  Widget _campo(TextEditingController c, String etichetta, String campo,
          {TextInputType? tipo, int? max, TextCapitalization maiuscole = TextCapitalization.none, FocusNode? focus}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          focusNode: focus,
          keyboardType: tipo,
          maxLength: max,
          textCapitalization: maiuscole,
          onChanged: (_) {
            if (_mancanti.contains(campo)) setState(() => _mancanti.remove(campo));
          },
          decoration: _decorazione(etichetta, campo).copyWith(counterText: ''),
        ),
      );

  Widget _titolo(String testo) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600)),
      );

  String _dataBreve(String? iso) =>
      iso == null || iso.length < 10 ? '' : '${iso.substring(8, 10)}.${iso.substring(5, 7)}.${iso.substring(2, 4)}';

  Future<void> _scegliGiorno() async {
    final scelto = await CalendarioRitiro.scegli(context,
        primo: _primoGiorno, ultimo: _ultimoGiorno, festivi: _festivi, attuale: _giorno); // nota 648 V3
    if (scelto == null || !mounted) return;
    setState(() {
      _giorno = scelto;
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

  Widget _collo(int i) {
    final t = _t;
    final c = _colli[i];
    Widget numero(TextEditingController campo, String etichetta, String chiave, {String? unita}) => TextField(
          controller: campo,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) {
            if (_mancanti.contains(chiave)) setState(() => _mancanti.remove(chiave));
          },
          decoration: _decorazione(etichetta, chiave).copyWith(suffixText: unita),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero, // nota 434 V29: niente riquadro intorno al collo
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('${t.t('collo')} ${i + 1}', style: TextStyle(color: Stile.grigio))),
          if (_colli.length > 1)
            IconButton(
              tooltip: t.t('togli_collo'),
              icon: Icon(Icons.close, color: Stile.grigio, size: 20),
              onPressed: () => setState(() => _colli.removeAt(i).dispose()),
            )
          else
            const SizedBox(height: 40),
        ]),
        Padding(
          padding: EdgeInsets.zero,
          child: Column(children: [
            DropdownButtonFormField<int>(
              initialValue: c.tipologia,
              isDense: true,
              decoration: _decorazione(t.t('tipologia'), 'tipologia_$i'),
              items: [for (final x in _tipologie) DropdownMenuItem(value: x['id'] as int, child: Text('${x['nome']}'))],
              onChanged: (v) => setState(() => c.tipologia = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: c.imballaggio,
              isDense: true,
              decoration: _decorazione(t.t('imballaggio'), 'imballaggio_$i'),
              items: [for (final x in _imballaggi) DropdownMenuItem(value: x['id'] as int, child: Text('${x['nome']}'))],
              onChanged: (v) => setState(() => c.imballaggio = v),
            ),
            const SizedBox(height: 12),
            numero(c.peso, t.t('peso_kg'), 'peso_$i'),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: numero(c.lunghezza, t.t('lunghezza_cm'), 'lung_$i', unita: 'cm')),
              const SizedBox(width: 8),
              Expanded(child: numero(c.larghezza, t.t('larghezza_cm'), 'larg_$i', unita: 'cm')),
              const SizedBox(width: 8),
              Expanded(child: numero(c.altezza, t.t('altezza_cm'), 'alt_$i', unita: 'cm')),
            ]),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      appBar: barraApp(context, titolo: widget.vettoriStaff != null ? TestiAdmin.t('nuovo_ritiro') : t.t('prenota_ritiro')),
      body: SafeArea(
        child: _attesa
            ? const Center(child: CircularProgressIndicator())
            : GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => FocusScope.of(context).unfocus(),
                child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
                  // Nota 373 V23: i due omini della rubrica
                  Row(children: [
                    Expanded(child: _titolo(t.t('indirizzo_ritiro'))),
                    IconButton(
                      tooltip: t.t('scegli_da_rubrica'),
                      iconSize: 28,
                      icon: const Icon(Icons.people, color: Stile.verde),
                      onPressed: _scegliDaRubrica,
                    ),
                  ]),
                  _campo(_societa, t.t('societa'), 'societa', maiuscole: TextCapitalization.words),
                  _campo(_contatto, t.t('nome'), 'contatto', maiuscole: TextCapitalization.words),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InkWell(
                      onTap: () async {
                        final n = await SceltaNazione.apri(context, _nazioni);
                        if (n != null) {
                          setState(() {
                            _nazione = n;
                            _mancanti.remove('nazione');
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: _decorazione(t.t('nazione'), 'nazione')
                            .copyWith(suffixIcon: const Icon(Icons.arrow_drop_down)),
                        child: Text(_nazione == null ? '' : '${_nazione!['nome']} (${_nazione!['codice']})'),
                      ),
                    ),
                  ),
                  // Nota 434 V22: Nazione, Indirizzo (suggerimenti di Google nella nazione scelta), Citta', CAP e Provincia
                  IndirizzoGoogle(
                    controller: _indirizzo,
                    codiceNazione: '${_nazione?['codice'] ?? ''}',
                    citta: _citta,
                    campo: (controller, focus) => _campo(controller, t.t('indirizzo'), 'indirizzo',
                        max: 35, maiuscole: TextCapitalization.words, focus: focus),
                    scelto: (d) => setState(() {
                      String v(String k) => '${d[k] ?? ''}'.trim();
                      if (v('indirizzo').isNotEmpty) _indirizzo.text = v('indirizzo');
                      if (v('citta').isNotEmpty) _citta.text = v('citta');
                      if (v('cap').isNotEmpty) _cap.text = v('cap');
                      final prov = v('provincia');
                      _provincia.text = prov.length > 3 ? '' : prov.toUpperCase();
                      _mancanti.clear();
                    }),
                  ),
                  IndirizzoGoogle(
                    controller: _citta,
                    codiceNazione: '${_nazione?['codice'] ?? ''}',
                    localita: true,
                    cap: _accordo.capFiltro,
                    campo: (controller, focus) =>
                        _campo(controller, t.t('citta'), 'citta', maiuscole: TextCapitalization.words, focus: focus),
                    scelto: (d) => setState(() {
                      _mancanti = {};
                      _accordo.scelta(d, daCitta: true);
                    }),
                  ),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // Nota 434 V21: CAP e provincia sulla stessa riga, citta' sotto a tutta larghezza
                    if (CampoCap.serve(_nazione)) ...[
                      Expanded(
                        child: IndirizzoGoogle(
                          controller: _cap,
                          codiceNazione: '${_nazione?['codice'] ?? ''}',
                          localita: true,
                          scelto: (d) => setState(() {
                            _mancanti = {};
                            _accordo.scelta(d, daCitta: false);
                          }),
                          campo: (controller, focus) => AvvisoCap(avviso: _accordo.avviso, child: CampoCap(
                            controller: controller,
                            focus: focus,
                            nazione: _nazione,
                            decorazione: _decorazione(t.t('cap'), 'cap'),
                            cambiato: () {
                              // nota 725 V2: corretto il CAP rosso, sparisce anche il messaggio
                              if (_mancanti.contains('cap')) {
                                setState(() {
                                  _mancanti.remove('cap');
                                  if (_mancanti.isEmpty) _errore = null;
                                });
                              }
                              _accordo.capScritto();
                            },
                          )),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else
                      const Spacer(),
                    SizedBox(
                        width: 96,
                        child: _campo(_provincia, t.t('prov'), 'provincia',
                            max: 3, maiuscole: TextCapitalization.characters)),
                  ]),
                  AvvisoCapScritta(avviso: _accordo.avviso), // nota 725 V3
                  _campo(_telefono, t.t('telefono'), 'telefono', tipo: TextInputType.phone, max: 15),
                  _campo(_email, t.t('email_campo'), 'email', tipo: TextInputType.emailAddress, max: 50),
                  PulisciCampi(pulisci: _pulisci),
                  _titolo(t.t('corriere_ritiro')),
                  // Nota 434 V21: pulsanti tutti della stessa larghezza, centrati, solo i nomi
                  LayoutBuilder(builder: (context, spazio) {
                    const colonne = 3;
                    const spazioFra = 8.0;
                    final larghezza = (spazio.maxWidth - spazioFra * (colonne - 1)) / colonne;
                    final manca = _mancanti.contains('vettore');
                    return Wrap(alignment: WrapAlignment.center, spacing: spazioFra, runSpacing: spazioFra, children: [
                      for (final v in _vettori)
                        SizedBox(
                          width: larghezza,
                          height: 44,
                          child: _vettore == v
                              ? ElevatedButton(
                                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                                  onPressed: () {},
                                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(v, maxLines: 1)),
                                )
                              : OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    side: manca ? const BorderSide(color: Stile.rosso, width: 2) : null,
                                  ),
                                  onPressed: () => setState(() {
                                    _vettore = v;
                                    _mancanti.remove('vettore');
                                  }),
                                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(v, maxLines: 1)),
                                ),
                        ),
                    ]);
                  }),
                  _titolo(t.t('ritiro')),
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
                  _campo(_punto, t.t('punto_ritiro'), 'punto', max: 25),
                  _campo(_note, t.t('note_ritiro'), 'note'),
                  _titolo(t.t('colli_titolo')),
                  for (var i = 0; i < _colli.length; i++) _collo(i),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(t.t('aggiungi_collo')),
                    onPressed: () => setState(() => _colli.add(_Collo()
                      ..tipologia = _colli.last.tipologia
                      ..imballaggio = _colli.last.imballaggio)),
                  ),
                  if (_errore != null) ...[
                    const SizedBox(height: 16),
                    Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _invio || occupato ? null : () => unTocco(_invia),
                    child: _invio || occupato
                        ? const SizedBox(
                            width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(widget.vettoriStaff != null ? TestiAdmin.t('salva_ritiro') : t.t('chiedi_ritiro')),
                  ),
                ]),
              ),
      ),
    );
  }
}
