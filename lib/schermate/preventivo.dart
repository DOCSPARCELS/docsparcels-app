import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../widget/primo_mancante.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/menu_ospite.dart';
import '../widget/scelta_nazione.dart';
import 'entrata.dart';
import 'nuova_spedizione.dart';
import 'profilo.dart';
import '../widget/striscia_servizio.dart';
import '../widget/campo_cap.dart';
import 'spedizione_ospite.dart';

/// Preventivo veloce: partenza, arrivo, documenti o pacco, colli e «Calcola».
/// I prezzi li calcola il server (/cliente/api/calcola), gli stessi dell'area cliente.
class SchermataPreventivo extends StatefulWidget {
  const SchermataPreventivo({super.key, this.pubblico = false});

  /// Nota 434 V7: dalla schermata di accesso, senza account: listino pubblico, niente rubrica,
  /// e al posto di «Spedisci» «Registrati per spedire» e «Accedi»
  final bool pubblico;

  @override
  State<SchermataPreventivo> createState() => _SchermataPreventivoState();
}

class _Collo {
  final peso = TextEditingController();
  final lunghezza = TextEditingController();
  final larghezza = TextEditingController();
  final altezza = TextEditingController();

  void dispose() {
    for (final c in [peso, lunghezza, larghezza, altezza]) {
      c.dispose();
    }
  }
}

class _Luogo {
  Map<String, dynamic>? nazione;
  final cap = TextEditingController();
  final citta = TextEditingController();

  /// Contatto scelto dalla rubrica (nota 373 V11): con «Spedisci» passa tutti i suoi dati
  Map<String, dynamic>? contatto;

  void dispose() {
    cap.dispose();
    citta.dispose();
  }
}

// Tipologie del gestionale: 1 = Documenti (DOCS), 2 = Merce (PKG)
const _tipologiaDocumenti = 1;
const _tipologiaPacco = 2;

class _SchermataPreventivoState extends State<SchermataPreventivo> {
  final _partenza = _Luogo();
  final _arrivo = _Luogo();
  final List<_Collo> _colli = [_Collo()];
  /// Nota 434 V21: all'apertura non e' scelto ne' «Documenti» ne' «Merce»
  int? _tipologia;

  /// Nota 434 V21: imballaggio, solo sul primo collo, con le regole del gestionale
  /// (Envelope, id 1, solo con i documenti e da solo). Elenco del cliente; senza account non c'e'.
  List<Map<String, dynamic>> _tuttiImballaggi = [];
  int? _imballaggio;

  List<Map<String, dynamic>> get _imballaggi =>
      _tuttiImballaggi.where((i) => _tipologia == _tipologiaDocumenti || i['id'] != 1).toList();
  List<Map<String, dynamic>> _nazioni = [];
  List<Map<String, dynamic>>? _tariffe;

  /// Nota 434 V31: la scelta Documenti/Merce, dove porta l'avviso dell'imballaggio
  final _chiaveTipo = GlobalKey();

  /// Nota 434 V29: motivi di esportazione (dogana della Spedisci senza account)
  List<Map<String, dynamic>> _motivi = [];

  /// Nota 434 V28: dati dell'ultimo calcolo, per spedire senza account con lo stesso prezzo
  Map<String, dynamic>? _ultimoCalcolo;

  /// Nota 373 V5: dopo «Calcola» la pagina scorre da sola fino alle tariffe
  final _chiaveTariffe = GlobalKey();

  /// Nota 373 V11: rubrica (caricata alla prima apertura) e tariffa toccata, che mostra «Spedisci»
  List<Map<String, dynamic>>? _rubrica;
  int? _tariffaScelta;
  Set<String> _mancanti = {};
  String? _errore;
  bool _attesa = false;

  /// Nota 434 V6: azienda (0) o privato (1), come nella nuova spedizione, cosi' il prezzo e' lo stesso
  int? _residenziale;

  /// Nota 434 V6: nazioni UE e territori fuori dogana, per avvisare subito della merce fuori UE
  Set<String> _ue = {};
  Map<String, dynamic> _territori = {};

  bool get _fuoriUe =>
      _tipologiaDaUsare != _tipologiaDocumenti &&
      _arrivo.nazione != null &&
      _ue.isNotEmpty &&
      Api.fuoriUe('${_arrivo.nazione?['codice'] ?? ''}', _arrivo.cap.text, _ue, _territori);

  @override
  void initState() {
    super.initState();
    _caricaNazioni();
  }

  @override
  void dispose() {
    _partenza.dispose();
    _arrivo.dispose();
    for (final c in _colli) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _caricaNazioni() async {
    try {
      // Nota 434 V29: anche senza account l'imballaggio (gli imballaggi di default del sito)
      final r = widget.pubblico
          ? [await Api.nazioni(pubblico: true), await Api.datiPubblici().catchError((_) => <String, dynamic>{})]
          : await Future.wait([Api.nazioni(), Api.datiNuovaSpedizione()]);
      try {
        final ue = await Api.nazioniUe(pubblico: widget.pubblico);
        _ue = ue.codici;
        _territori = ue.territori;
      } on ErroreApi catch (_) {
        // senza l'elenco UE l'avviso non compare: lo dira' la nuova spedizione
      }
      final nazioni = r[0] as List<Map<String, dynamic>>;
      _tuttiImballaggi = (((r[1] as Map<String, dynamic>)['imballaggi'] as List?) ?? []).cast<Map<String, dynamic>>();
      _motivi = (((r[1] as Map<String, dynamic>)['motivi_esportazione'] as List?) ?? []).cast<Map<String, dynamic>>();
      // Nota 373 V18: partenza gia' compilata con l'indirizzo del cliente
      final m = ((r[1] as Map<String, dynamic>)['mittente'] as Map?) ?? {};
      if (!mounted) return;
      setState(() {
        _nazioni = nazioni;
        final codice = '${m['codice_nazione'] ?? ''}'.trim().toUpperCase();
        _partenza.nazione ??= nazioni.where((n) => n['codice'] == (codice.isEmpty ? 'IT' : codice)).firstOrNull;
        if (_partenza.cap.text.isEmpty) _partenza.cap.text = '${m['cap'] ?? ''}'.trim();
        if (_partenza.citta.text.isEmpty) _partenza.citta.text = '${m['citta'] ?? ''}'.trim();
      });
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    }
  }

  Future<void> _gestisciErrore(ErroreApi e) async {
    if (widget.pubblico) {
      // senza accesso non c'e' una chiave da rinnovare: si mostra il messaggio del server
      if (mounted) setState(() => _errore = e.messaggio ?? Testi.di(context).errore(e.codice));
      return;
    }
    if (e.codice == 'chiave_non_valida') {
      await Api.esci();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
      return;
    }
    if (mounted) setState(() => _errore = Testi.di(context).errore(e.codice));
  }

  static double _numero(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  bool _capObbligatorio(_Luogo l) => l.nazione?['cap_obbligatorio'] != false;

  Set<String> _campiMancanti() {
    final mancanti = <String>{};
    for (final (nome, luogo) in [('p', _partenza), ('a', _arrivo)]) {
      if (luogo.nazione == null) mancanti.add('${nome}_nazione');
      if (_capObbligatorio(luogo) && luogo.cap.text.trim().isEmpty) mancanti.add('${nome}_cap');
      if (luogo.citta.text.trim().isEmpty) mancanti.add('${nome}_citta');
    }
    for (var i = 0; i < _colli.length; i++) {
      if (_numero(_colli[i].peso) <= 0) mancanti.add('peso_$i');
    }
    if (_residenziale == null) mancanti.add('residenziale');
    if (_tipologia == null) mancanti.add('tipologia');
    if (_imballaggi.isNotEmpty && _imballaggio == null) mancanti.add('imballaggio');
    return mancanti;
  }

  /// Peso volumetrico di un collo (cm, divisore 5000)
  static double _volumetrico(_Collo c) => _numero(c.lunghezza) * _numero(c.larghezza) * _numero(c.altezza) / 5000;

  /// Nota 373 V19 (regola decisa da Luca): si chiede conferma delle misure quando un collo ha il
  /// volumetrico oltre 2,5 kg e almeno 3,5 volte il peso reale. Solo un avviso: si puo' confermare.
  static const _sogliaVolumetrico = 2.5;
  static const _rapportoSospetto = 3.5;

  Future<bool> _misureConfermate() async {
    final testi = Testi.di(context);
    for (final c in _colli) {
      final vol = _volumetrico(c);
      final reale = _numero(c.peso);
      if (vol > _sogliaVolumetrico && vol >= reale * _rapportoSospetto) {
        final kg = vol.toStringAsFixed(1).replaceAll('.', testi.lingua == 'en' ? '.' : ',');
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
            icon: const Icon(Icons.straighten, color: Stile.verde, size: 40),
            content: Text(testi.t('misure_sicuro').replaceAll('{kg}', kg), textAlign: TextAlign.center),
            actions: [
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(d, false), child: Text(testi.t('correggi')))),
                const SizedBox(width: 12),
                Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(d, true), child: Text(testi.t('si')))),
              ]),
            ],
          ),
        );
        if (ok != true) return false;
        break;
      }
    }
    return true;
  }

  /// Nota 434 V23: la regola dei documenti oltre 2,5 kg e' quella del gestionale
  /// (regola_documenti sul server, peso tassato totale): il server risponde con l'avviso
  int get _tipologiaDaUsare => _tipologia ?? _tipologiaPacco;

  /// Nota 373 V18: inverte partenza e arrivo
  void _inverti() {
    setState(() {
      final n = _partenza.nazione;
      final cap = _partenza.cap.text;
      final citta = _partenza.citta.text;
      final contatto = _partenza.contatto;
      _partenza.nazione = _arrivo.nazione;
      _partenza.cap.text = _arrivo.cap.text;
      _partenza.citta.text = _arrivo.citta.text;
      _partenza.contatto = _arrivo.contatto;
      _arrivo.nazione = n;
      _arrivo.cap.text = cap;
      _arrivo.citta.text = citta;
      _arrivo.contatto = contatto;
    });
    _cambiato();
  }

  Future<void> _calcola() async {
    FocusScope.of(context).unfocus();
    final testi = Testi.di(context);
    final mancanti = _campiMancanti();
    if (mancanti.isEmpty && !await _misureConfermate()) return;
    if (!mounted) return;
    setState(() {
      _mancanti = mancanti;
      _tariffe = null;
      _errore = mancanti.isEmpty
          ? null
          : mancanti.contains('tipologia')
              ? testi.t('scegli_documenti_merce')
              : testi.t('errore_campi_mancanti');
    });
    if (mancanti.isNotEmpty) {
      mostraPrimoMancante(context);
      return;
    }
    setState(() => _attesa = true);
    try {
      final Map<String, dynamic> dati = {
        'mitt_codice_nazione': _partenza.nazione!['codice'],
        'dest_codice_nazione': _arrivo.nazione!['codice'],
        'mitt_cap': _partenza.cap.text.trim(),
        'dest_cap': _arrivo.cap.text.trim(),
        'mitt_citta': _partenza.citta.text.trim(),
        'dest_citta': _arrivo.citta.text.trim(),
        'residenziale': _residenziale,
        'colli': [
          for (final c in _colli)
            {
              'tipologia': _tipologiaDaUsare,
              // Nota 434 V21: l'imballaggio e' quello del primo collo
              'imballaggio': identical(c, _colli.first) && _imballaggio != null ? _imballaggio : '',
              'peso': _numero(c.peso),
              'lunghezza': _numero(c.lunghezza),
              'larghezza': _numero(c.larghezza),
              'altezza': _numero(c.altezza),
            }
        ],
      };
      _ultimoCalcolo = {...dati, 'tipologia': '$_tipologiaDaUsare'};
      // Nota 434 V7: senza accesso il listino pubblico del sito (la tipologia 1 sono i documenti)
      final tariffe = widget.pubblico
          ? await Api.preventivoPubblico({...dati, 'tipologia': '$_tipologiaDaUsare'})
          : await Api.calcola(dati);
      if (!mounted) return;
      setState(() {
        _tariffe = tariffe;
        if (tariffe.isEmpty) _errore = testi.t('errore_nessuna_tariffa');
      });
      if (tariffe.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final destinazione = _chiaveTariffe.currentContext;
          if (destinazione != null) {
            Scrollable.ensureVisible(destinazione,
                duration: const Duration(milliseconds: 400), curve: Curves.easeOut, alignment: 0.05);
          }
        });
      }
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// I dati sono cambiati: le tariffe mostrate non valgono piu'.
  void _cambiato() {
    if (_tariffe != null || _errore != null || _mancanti.isNotEmpty) {
      setState(() {
        _tariffe = null;
        _tariffaScelta = null;
        _errore = null;
        _mancanti = {};
      });
    }
  }

  Future<void> _dallaRubrica(_Luogo luogo) async {
    final t = Testi.di(context);
    if (_rubrica == null) {
      try {
        _rubrica = await Api.rubrica();
      } on ErroreApi catch (e) {
        await _gestisciErrore(e);
      }
      if (!mounted || _rubrica == null) return;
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
    setState(() {
      final codice = '${scelto['codice_nazione_op'] ?? ''}'.toUpperCase();
      luogo.nazione = _nazioni.where((n) => '${n['codice']}'.toUpperCase() == codice).firstOrNull ?? luogo.nazione;
      luogo.cap.text = '${scelto['cap_op'] ?? ''}'.trim();
      luogo.citta.text = '${scelto['citta_op'] ?? ''}'.trim();
      luogo.contatto = scelto;
      _mancanti = {};
    });
    _cambiato();
  }

  /// «Spedisci» su una tariffa: Nuova spedizione con i dati del preventivo gia' scritti
  void _spedisci(Map<String, dynamic> tariffa) {
    Map<String, dynamic> lato(_Luogo l) => {
          'codice_nazione': l.nazione?['codice'],
          'cap': l.cap.text.trim(),
          'citta': l.citta.text.trim(),
          'contatto': l.contatto,
        };
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SchermataNuovaSpedizione(daPreventivo: {
              'mitt': lato(_partenza),
              'dest': lato(_arrivo),
              // Nota 373 V22: la tipologia con cui e' stato calcolato il prezzo (documenti oltre 2,5 kg = merce)
              'documenti': _tipologiaDaUsare == _tipologiaDocumenti,
              'colli': [
                for (final c in _colli)
                  {
                    if (identical(c, _colli.first) && _imballaggio != null) 'imballaggio': _imballaggio,
                    'peso': c.peso.text.trim(),
                    'lunghezza': c.lunghezza.text.trim(),
                    'larghezza': c.larghezza.text.trim(),
                    'altezza': c.altezza.text.trim(),
                  }
              ],
              'servizio_id': tariffa['id'],
              'residenziale': _residenziale,
            })));
  }

  /// Nota 434 V28: senza account. Nota 434 V29: fuori UE anche la merce, con i dati della dogana
  Future<void> _spedisciOspite(Map<String, dynamic> tariffa) async {
    final testi = Testi.di(context);
    if (_fuoriUe && _motivi.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          icon: Icon(Icons.info_outline, color: Stile.grigio, size: 48),
          content: Text(testi.t('ospite_fuori_ue'), textAlign: TextAlign.center),
          actions: [
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c), child: Text(testi.t('chiudi')))),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(c);
                    apriRegistrazione(context);
                  },
                  child: Text(testi.t('registrati')),
                ),
              ),
            ]),
          ],
        ),
      );
      return;
    }
    final calcolo = _ultimoCalcolo;
    if (calcolo == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SchermataSpedizioneOspite(
              calcolo: calcolo,
              tariffa: tariffa,
              nazioneMitt: '${_partenza.nazione?['nome'] ?? ''}',
              nazioneDest: '${_arrivo.nazione?['nome'] ?? ''}',
              fuoriUe: _fuoriUe,
              motivi: _motivi,
            )));
  }

  Future<void> _scegliNazione(_Luogo luogo) async {
    final scelta = await SceltaNazione.apri(context, _nazioni);
    if (scelta == null) return;
    setState(() {
      luogo.nazione = scelta;
      _mancanti.removeWhere((m) => m.endsWith('_nazione'));
    });
    _cambiato();
  }

  InputDecoration _decorazione(String etichetta, String campo) => InputDecoration(
        labelText: etichetta,
        isDense: true,
        enabledBorder: _mancanti.contains(campo)
            ? const OutlineInputBorder(borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.rosso, width: 2))
            : null,
      );

  Widget _titolo(String testo, {VoidCallback? rubrica}) => Padding(
        padding: EdgeInsets.only(top: rubrica == null ? 20 : 8, bottom: rubrica == null ? 10 : 2),
        child: Row(children: [
          Expanded(child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600))),
          // Nota 373 V11: come nel gestionale, l'iconcina apre la rubrica
          if (rubrica != null)
            IconButton(
              tooltip: Testi.di(context).t('scegli_da_rubrica'),
              icon: const Icon(Icons.people, color: Stile.verde),
              onPressed: rubrica,
            ),
        ]),
      );

  Widget _luogo(Testi testi, _Luogo luogo, String prefisso) {
    final nazione = luogo.nazione;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: _nazioni.isEmpty ? null : () => _scegliNazione(luogo),
          child: InputDecorator(
            decoration: _decorazione(testi.t('nazione'), '${prefisso}_nazione')
                .copyWith(suffixIcon: const Icon(Icons.arrow_drop_down)),
            child: Text(nazione == null ? '' : '${nazione['nome']} (${nazione['codice']})'),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nota 373 V18: CAP come nel gestionale (obbligatorio con formato, o niente se la nazione non lo ha)
            if (CampoCap.serve(nazione)) ...[
              SizedBox(
                width: 130,
                child: CampoCap(
                  controller: luogo.cap,
                  nazione: nazione,
                  decorazione: _decorazione(testi.t('cap'), '${prefisso}_cap'),
                  cambiato: () {
                    luogo.contatto = null;
                    _cambiato();
                  },
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: TextField(
                controller: luogo.citta,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  luogo.contatto = null;
                  _cambiato();
                },
                decoration: _decorazione(testi.t('citta'), '${prefisso}_citta'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _numeroCampo(TextEditingController c, String etichetta, String campo, {String? unita}) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _cambiato(),
        decoration: _decorazione(etichetta, campo).copyWith(suffixText: unita),
      );

  /// Nota 434 V22: come nel form dell'ufficio, un valore non indicato svuota il campo
  void _misureImballaggio(_Collo c, int? imballaggio, Testi testi) {
    final dati = _tuttiImballaggi.where((i) => i['id'] == imballaggio).firstOrNull;
    if (dati == null) return;
    String n(dynamic v) {
      final numero = v is num ? v : num.tryParse('${v ?? ''}');
      if (numero == null || numero <= 0) return '';
      final testo = numero == numero.roundToDouble() ? numero.toStringAsFixed(0) : '$numero';
      return testi.lingua == 'en' ? testo : testo.replaceAll('.', ',');
    }

    c.peso.text = n(dati['peso']);
    c.lunghezza.text = n(dati['lunghezza']);
    c.larghezza.text = n(dati['larghezza']);
    c.altezza.text = n(dati['altezza']);
  }

  Future<void> _avvisoEnvelope() {
    final testi = Testi.di(context);
    return showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(testi.t('envelope_unico'), textAlign: TextAlign.center),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(testi.t('ok')))],
      ),
    );
  }

  Widget _collo(Testi testi, int i) {
    final c = _colli[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.zero, // nota 434 V29: niente riquadro intorno al collo
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('${testi.t('collo')} ${i + 1}', style: TextStyle(color: Stile.grigio))),
              if (_colli.length > 1)
                IconButton(
                  tooltip: testi.t('togli_collo'),
                  icon: Icon(Icons.close, color: Stile.grigio, size: 20),
                  onPressed: () {
                    setState(() {
                      _colli.removeAt(i).dispose();
                      _mancanti.clear();
                    });
                    _cambiato();
                  },
                )
              else
                const SizedBox(height: 40),
            ],
          ),
          Padding(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                // Nota 434 V21: imballaggio solo sul primo collo
                if (i == 0 && _imballaggi.isNotEmpty) ...[
                  // Nota 434 V31: prima Documenti o Merce, poi l'imballaggio
                  CampoBloccato(
                    bloccato: _tipologia == null,
                    avviso: testi.t('prima_documenti_o_merce'),
                    vai: _chiaveTipo,
                    child: DropdownButtonFormField<int>(
                    key: ValueKey('imballaggio_$_imballaggio$_tipologia'),
                    initialValue: _imballaggi.any((im) => im['id'] == _imballaggio) ? _imballaggio : null,
                    isDense: true,
                    decoration: InputDecoration(
                      labelText: testi.t('imballaggio'),
                      enabledBorder: _mancanti.contains('imballaggio')
                          ? const OutlineInputBorder(borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.rosso, width: 2))
                          : null,
                    ),
                    items: [
                      for (final im in _imballaggi) DropdownMenuItem(value: im['id'] as int, child: Text('${im['nome']}')),
                    ],
                    onChanged: (v) {
                      if (v == 1 && _colli.length > 1) {
                        _avvisoEnvelope();
                        setState(() {});
                        return;
                      }
                      setState(() {
                        _imballaggio = v;
                        _mancanti.remove('imballaggio');
                        // Nota 434 V22: peso e misure dalla sezione Imballaggi del gestionale
                        _misureImballaggio(c, v, testi);
                      });
                      _cambiato();
                    },
                  ),
                  ),
                  const SizedBox(height: 12),
                ],
                _numeroCampo(c.peso, testi.t('peso_kg'), 'peso_$i'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _numeroCampo(c.lunghezza, testi.t('lunghezza_cm'), '', unita: 'cm')),
                    const SizedBox(width: 8),
                    Expanded(child: _numeroCampo(c.larghezza, testi.t('larghezza_cm'), '', unita: 'cm')),
                    const SizedBox(width: 8),
                    Expanded(child: _numeroCampo(c.altezza, testi.t('altezza_cm'), '', unita: 'cm')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tariffa(Testi testi, Map<String, dynamic> t) {
    final scelta = _tariffaScelta != null && _tariffaScelta == t['id'];
    return GestureDetector(
      onTap: () => setState(() => _tariffaScelta = scelta ? null : t['id'] as int?),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        // Nota 434 V20: la tariffa toccata ha il bordo verde
        decoration: BoxDecoration(
          color: context.colori.card,
          borderRadius: Stile.angoli,
          border: Border.all(color: scelta ? Stile.verdeTesto : context.colori.bordo, width: scelta ? 2 : 1),
        ),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // nota 373 V17: striscia tre volte piu' larga, sfumata verso destra
            StrisciaServizio(colore: StrisciaServizio.daTesto(t['colore'])),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text('${t['nome'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600))),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // nota 373 V17: importo nero (bianco nel tema scuro), come il nome
                          Text(SchermataProfiloState.euro((t['totale'] as num?) ?? 0, testi.lingua),
                              style: TextStyle(color: context.colori.testo, fontWeight: FontWeight.w600, fontSize: 16)),
                          if (t['iva_inclusa'] == true)
                            Text(testi.t('iva_inclusa'), style: TextStyle(color: Stile.grigio, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                  // Nota 373 V11: toccando la tariffa compare «Spedisci» dentro il box.
                  // Nota 434 V20: blu come la barra in alto, scritta bianca, senza mappamondo
                  if (scelta) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Stile.blu, foregroundColor: Colors.white, minimumSize: const Size(140, 42)),
                        // Nota 434 V28: senza account si spedisce e si paga con la carta
                        onPressed: () => widget.pubblico ? _spedisciOspite(t) : _spedisci(t),
                        child: Text(testi.t('spedisci'), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final testi = Testi.di(context);
    return Scaffold(
      appBar: barraApp(context, titolo: testi.t('preventivo_veloce')),
      // Nota 434 V20: menu di chi non ha l'account
      bottomNavigationBar: widget.pubblico ? const MenuOspite(attiva: 0) : null,
      // Un tocco fuori dai campi chiude la tastiera
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _titolo(testi.t('partenza'), rubrica: widget.pubblico ? null : () => _dallaRubrica(_partenza)),
            _luogo(testi, _partenza, 'p'),
            // Nota 373 V18: inverte partenza e arrivo
            Center(
              // nota 373 V23: senza bordo
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Stile.verdeTesto),
                icon: const Icon(Icons.swap_vert),
                label: Text(testi.t('inverti')),
                onPressed: _inverti,
              ),
            ),
            _titolo(testi.t('arrivo'), rubrica: widget.pubblico ? null : () => _dallaRubrica(_arrivo)),
            _luogo(testi, _arrivo, 'a'),
            // Nota 434 V6: azienda o privato, come nella nuova spedizione (cambia il prezzo)
            const SizedBox(height: 12),
            Text(testi.t('destinatario_e'),
                style: TextStyle(color: _mancanti.contains('residenziale') ? Stile.rosso : Stile.grigio)),
            Row(children: [
              for (final (valore, chiave) in [(0, 'azienda'), (1, 'privato')])
                Expanded(
                  child: RadioListTile<int>(
                    contentPadding: EdgeInsets.zero,
                    activeColor: Stile.verde,
                    value: valore,
                    groupValue: _residenziale,
                    title: Text(testi.t(chiave)),
                    onChanged: (v) {
                      setState(() => _residenziale = v);
                      _cambiato();
                    },
                  ),
                ),
            ]),
            // Nota 434 V22 (proposta V16)
            Text(testi.t('prezzo_azienda_privato'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              key: _chiaveTipo,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: Stile.verdePulsanti,
                selectedForegroundColor: Colors.white,
                shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                side: _mancanti.contains('tipologia') ? const BorderSide(color: Stile.rosso, width: 2) : null,
              ),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: _tipologiaDocumenti, label: Text(testi.t('documenti'))),
                ButtonSegment(value: _tipologiaPacco, label: Text(testi.t('merce'))),
              ],
              selected: _tipologia == null ? <int>{} : {_tipologia!},
              emptySelectionAllowed: true,
              onSelectionChanged: (s) {
                if (s.isEmpty) return;
                setState(() {
                  _tipologia = s.first;
                  _mancanti.remove('tipologia');
                  // l'Envelope vale solo per i documenti
                  if (_tipologia != _tipologiaDocumenti && _imballaggio == 1) _imballaggio = null;
                });
                _cambiato();
              },
            ),
            // Nota 434 V6: merce fuori UE detta subito, non al passo dei colli della spedizione
            if (_fuoriUe)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(testi.t('fuori_ue_avviso'),
                    textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso, fontSize: 13)),
              ),
            const SizedBox(height: 20),
            for (var i = 0; i < _colli.length; i++) _collo(testi, i),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Stile.verdeTesto,
                side: BorderSide(color: Stile.bordoVerde),
                shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.add),
              label: Text(testi.t('aggiungi_collo')),
              onPressed: () {
                // Nota 434 V21: l'Envelope si spedisce da solo, come nel gestionale
                if (_imballaggio == 1) {
                  _avvisoEnvelope();
                  return;
                }
                setState(() => _colli.add(_Collo()));
                _cambiato();
              },
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _attesa ? null : _calcola,
              child: _attesa
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(testi.t('calcola')),
            ),
            if (_errore != null) ...[
              const SizedBox(height: 16),
              Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
            ],
            if (_tariffe != null && _tariffe!.isNotEmpty) ...[
              KeyedSubtree(key: _chiaveTariffe, child: _titolo(testi.t('tariffe'))),
              for (final t in _tariffe!) _tariffa(testi, t),
              // Nota 434 V7: senza accesso valgono i prezzi pubblici. Nota 434 V20: niente pulsante unico
              // sotto (si spedisce dal box toccato); «Accedi» e' nel menu in basso
              if (widget.pubblico) ...[
                const SizedBox(height: 12),
                Text(testi.t('prezzi_pubblici'), textAlign: TextAlign.center,
                    style: TextStyle(color: Stile.grigio, fontSize: 12)),
              ],
              // Nota 434 V20: «Nuovo preventivo» riapre il preventivo da capo
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => SchermataPreventivo(pubblico: widget.pubblico))),
                child: Text(testi.t('nuovo_preventivo'), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ]),
        ),
      ),
      ),
    );
  }
}
