import 'package:flutter/material.dart';

import '../admin/fornitori.dart';
import '../admin/per_cliente.dart';
import '../admin/home_staff.dart';
import '../admin/testi_admin.dart';
import '../servizi/api.dart';
import '../widget/un_tocco.dart';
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
import '../widget/pulsanti.dart';
import '../widget/servizio_card.dart';
import '../widget/accordo_cap_citta.dart';
import '../widget/campo_cap.dart';
import '../widget/indirizzo_google.dart';
import 'spedizione_ospite.dart';
import '../widget/avviso_cap.dart';

/// Preventivo veloce: partenza, arrivo, documenti o pacco, colli e «Calcola».
/// I prezzi li calcola il server (/cliente/api/calcola), gli stessi dell'area cliente.
class SchermataPreventivo extends StatefulWidget {
  const SchermataPreventivo({super.key, this.pubblico = false, this.arrivo, this.partenza, this.preventivo});

  /// Nota 623 (staff): preventivo salvato riaperto dall'elenco Preventivi (GET /admin/preventivo/<id>):
  /// luoghi, contatti, colli e azienda/privato gia' scritti; «Salva» riscrive lo stesso numero
  final Map<String, dynamic>? preventivo;

  /// Nota 617 V3 (staff, scheda del contatto): «Spedisci» mette il contatto in arrivo,
  /// «Ricevi» in partenza (contatto del gestionale, campi *_op)
  final Map<String, dynamic>? arrivo;
  final Map<String, dynamic>? partenza;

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

  /// Nota 725: provincia come nella spedizione (non serve per calcolare, passa con «Spedisci»)
  final provincia = TextEditingController();

  /// Contatto scelto dalla rubrica (nota 373 V11): con «Spedisci» passa tutti i suoi dati
  Map<String, dynamic>? contatto;

  /// Nota 725: la provincia che arriva da fuori (rubrica, mittente, preventivo): una sigla, come
  /// la scelta di Google nella spedizione; un nome per intero non si scrive
  void mettiProvincia(dynamic p) {
    final testo = p == null ? '' : '$p'.trim();
    provincia.text = testo.length > 3 ? '' : testo.toUpperCase();
  }

  void dispose() {
    cap.dispose();
    citta.dispose();
    provincia.dispose();
  }
}

// Tipologie del gestionale: 1 = Documenti (DOCS), 2 = Merce (PKG)
const _tipologiaDocumenti = 1;
const _tipologiaPacco = 2;

class _SchermataPreventivoState extends State<SchermataPreventivo> with UnTocco<SchermataPreventivo> {
  final _partenza = _Luogo();

  /// Nota 617 V3: contatto della scheda gia' messo (una volta sola)
  bool _contattoMesso = false;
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

  /// Nota 510 V13: staff, i fornitori di ogni servizio (stesso indirizzo del gestionale)
  Map<String, dynamic>? _fornitori;
  bool _fornitoriAttesa = false;
  String? _fornitoriErrore;
  int _giroFornitori = 0;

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
    for (final a in _accordi.values) {
      a.dispose();
    }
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
      _tuttiImballaggi = (((r[1] as Map<String, dynamic>)['imballaggi'] as List?) ?? [])
          .cast<Map<String, dynamic>>()
          // Nota 459 V2: anche senza account l'Envelope (id 1) si chiama «Envelope A4», come
          // nell'area clienti (area_cliente.py); l'elenco pubblico del server lo chiama «Envelope»
          .map((i) => i['id'] == 1 ? {...i, 'nome': 'Envelope A4'} : i)
          .toList();
      _motivi = (((r[1] as Map<String, dynamic>)['motivi_esportazione'] as List?) ?? []).cast<Map<String, dynamic>>();
      // Nota 373 V18: partenza gia' compilata con l'indirizzo del cliente
      final m = ((r[1] as Map<String, dynamic>)['mittente'] as Map?) ?? {};
      if (!mounted) return;
      setState(() {
        _nazioni = nazioni;
        final codice = '${m['codice_nazione'] ?? ''}'.trim().toUpperCase();
        _partenza.nazione ??= nazioni.where((n) => n['codice'] == (codice.isEmpty ? 'IT' : codice)).firstOrNull;
        if (_partenza.cap.text.isEmpty) _partenza.cap.text = '${m['cap'] ?? ''}'.trim();
        if (_partenza.citta.text.isEmpty) {
          _partenza.citta.text = '${m['citta'] ?? ''}'.trim();
          _partenza.mettiProvincia(m['provincia']); // nota 725
        }
        // Nota 617 V3: il contatto della scheda come arrivo (Spedisci) o partenza (Ricevi)
        void metti(_Luogo luogo, Map<String, dynamic> c) {
          final cn = '${c['codice_nazione_op'] ?? ''}'.toUpperCase();
          luogo.nazione = nazioni.where((n) => '${n['codice']}'.toUpperCase() == cn).firstOrNull ?? luogo.nazione;
          luogo.cap.text = '${c['cap_op'] ?? ''}'.trim();
          luogo.citta.text = '${c['citta_op'] ?? ''}'.trim();
          luogo.mettiProvincia(c['provincia_op']);
          luogo.contatto = c;
        }

        if (!_contattoMesso) {
          _contattoMesso = true;
          if (widget.arrivo != null) {
            metti(_arrivo, widget.arrivo!);
            // la partenza non e' il contatto: si scrive
            _partenza.cap.clear();
            _partenza.citta.clear();
            _partenza.provincia.clear();
          }
          if (widget.partenza != null) metti(_partenza, widget.partenza!);
          if (widget.preventivo != null) _mettiPreventivo(widget.preventivo!, nazioni);
        }
      });
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    }
  }

  /// Nota 623: i dati del preventivo riaperto
  void _mettiPreventivo(Map<String, dynamic> p, List<Map<String, dynamic>> nazioni) {
    String v(dynamic x) => x == null ? '' : '$x'.trim();
    void luogo(_Luogo l, Map? lato) {
      if (lato == null) return;
      final cn = v(lato['codice_nazione']).toUpperCase();
      l.nazione = nazioni.where((n) => '${n['codice']}'.toUpperCase() == cn).firstOrNull ?? l.nazione;
      l.cap.text = v(lato['cap']);
      l.citta.text = v(lato['citta']);
      l.contatto = (lato['contatto'] as Map?)?.cast<String, dynamic>();
      // Nota 725: la provincia salvata (o quella del contatto, coi server di prima)
      l.mettiProvincia(v(lato['provincia']).isNotEmpty ? lato['provincia'] : l.contatto?['provincia_op']);
    }

    luogo(_partenza, p['mitt'] as Map?);
    luogo(_arrivo, p['dest'] as Map?);
    final colli = ((p['colli'] as List?) ?? const []).cast<Map>();
    if (colli.isNotEmpty) {
      for (final c in _colli) {
        c.dispose();
      }
      _colli.clear();
      String misura(dynamic x) {
        final n = x is num ? x : num.tryParse(v(x));
        if (n == null || n == 0) return '';
        return n == n.roundToDouble() ? '${n.toInt()}' : n.toString().replaceAll('.', ',');
      }

      for (final c in colli) {
        final collo = _Collo();
        collo.peso.text = misura(c['peso']);
        collo.lunghezza.text = misura(c['lunghezza']);
        collo.larghezza.text = misura(c['larghezza']);
        collo.altezza.text = misura(c['altezza']);
        _colli.add(collo);
      }
      final tipologia = int.tryParse(v(colli.first['tipologia']));
      _tipologia = tipologia == _tipologiaDocumenti ? _tipologiaDocumenti : _tipologiaPacco;
      _imballaggio = int.tryParse(v(colli.first['imballaggio']));
    }
    final residenziale = p['residenziale'];
    if (residenziale is int) _residenziale = residenziale;
    _preventivoId = (p['id'] as num?)?.toInt();
  }

  /// Nota 550: scelto un altro cliente dalla riga Società: rubrica, imballaggi, prezzi e partenza
  /// (l'indirizzo del cliente) sono del nuovo cliente; l'arrivo resta quello scritto
  void _clienteCambiato() {
    setState(() {
      _rubrica = null;
      _tuttiImballaggi = [];
      _imballaggio = null;
      _partenza.nazione = null;
      _partenza.cap.clear();
      _partenza.citta.clear();
      _partenza.provincia.clear();
      _partenza.contatto = null;
      _tariffe = null;
      _tariffaScelta = null;
      _errore = null;
      _mancanti = {};
      _fornitori = null;
      _fornitoriErrore = null;
      _fornitoriAttesa = false;
      _giroFornitori++;
    });
    _caricaNazioni();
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
      final provincia = _partenza.provincia.text;
      final contatto = _partenza.contatto;
      _partenza.nazione = _arrivo.nazione;
      _partenza.cap.text = _arrivo.cap.text;
      _partenza.citta.text = _arrivo.citta.text;
      _partenza.provincia.text = _arrivo.provincia.text;
      _partenza.contatto = _arrivo.contatto;
      _arrivo.nazione = n;
      _arrivo.cap.text = cap;
      _arrivo.citta.text = citta;
      _arrivo.provincia.text = provincia;
      _arrivo.contatto = contatto;
    });
    _cambiato();
  }

  Future<void> _calcola() async {
    FocusScope.of(context).unfocus();
    final testi = Testi.di(context);
    final mancanti = _campiMancanti();
    // Nota 550: CAP e citta' scritti a mano devono andare d'accordo anche senza aver scelto un suggerimento
    if (mancanti.isEmpty) {
      for (final a in _accordi.values) {
        if (!await a.controlla()) {
          if (mounted) mostraPrimoMancante(context);
          return;
        }
      }
    }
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
      // Nota 461 V3: prima i servizi a domicilio, poi quelli con il punto (come nella nuova spedizione)
      const point = {14, 810, 811, 812, 813, 814};
      setState(() {
        _tariffe = [
          ...tariffe.where((s) => !point.contains(s['id'])),
          ...tariffe.where((s) => point.contains(s['id'])),
        ];
        if (tariffe.isEmpty) _errore = testi.t('errore_nessuna_tariffa');
      });
      if (_preventivoStaff && tariffe.isNotEmpty) _caricaFornitori(dati, tariffe);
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

  /// Nota 510 V13: le card dei fornitori di ogni servizio, come nel form del preventivo del
  /// gestionale (POST /api/preventivo/tariffe_corriere, stessi campi; senza preventivo_id non salva
  /// niente). ATTENZIONE: il gestionale chiede i prezzi ai corrieri in quel momento.
  Future<void> _caricaFornitori(Map<String, dynamic> dati, List<Map<String, dynamic>> tariffe) async {
    final giro = ++_giroFornitori;
    setState(() {
      _fornitori = null;
      _fornitoriErrore = null;
      _fornitoriAttesa = true;
    });
    try {
      final colli = (dati['colli'] as List).cast<Map<String, dynamic>>();
      final r = await Api.fornitoriPreventivoStaff({
        'servizi_ids': [for (final t in tariffe) t['id']],
        'servizi': [
          for (final t in tariffe) {'id': t['id'], 'nome': t['nome'], 'tariffa_base': t['tariffa'] ?? t['nolo']}
        ],
        'mitt_cap': dati['mitt_cap'],
        'mitt_citta': dati['mitt_citta'],
        'mitt_codice_nazione': dati['mitt_codice_nazione'],
        'dest_cap': dati['dest_cap'],
        'dest_citta': dati['dest_citta'],
        'dest_codice_nazione': dati['dest_codice_nazione'],
        'tipo_spedizione': _tipologiaDaUsare == _tipologiaDocumenti ? 'DOCS' : 'PKG',
        // Nota 623: _residenziale e' 0/1 (prima il confronto con true dava sempre 0)
        'residenziale_radio': _residenziale == 1 ? 1 : 0,
        'fatturazione': 1,
        'mitt_codice_cliente': Api.perCliente == SchermataSceltaCliente.codiceOccasionale ? '' : (Api.perCliente ?? ''),
        'colli_form': [
          for (final c in colli)
            {
              'peso': c['peso'],
              'lunghezza': c['lunghezza'],
              'larghezza': c['larghezza'],
              'altezza': c['altezza'],
              'imballaggio': c['imballaggio'],
            }
        ],
      });
      if (!mounted || giro != _giroFornitori) return;
      setState(() => _fornitori = ((r['tariffe_per_servizio'] as Map?) ?? {}).cast<String, dynamic>());
    } on ErroreApi catch (e) {
      if (mounted && giro == _giroFornitori) {
        setState(() => _fornitoriErrore = e.messaggio ?? TestiAdmin.t('errore_caricamento'));
      }
    } finally {
      if (mounted && giro == _giroFornitori) setState(() => _fornitoriAttesa = false);
    }
  }

  /// Nota 510 V19: nel preventivo dello staff le tariffe sono i box del servizio del gestionale:
  /// toccandone uno si aprono i suoi fornitori (acquisto, «+€ sul totale», la vendita del box segue
  /// la card scelta) e in fondo «Spedisci». Un elenco solo: niente sezione Fornitori a parte.
  bool get _preventivoStaff => Api.staff && !widget.pubblico;

  List<Widget> _elencoStaff(Testi testi) {
    final nomi = {
      for (final t in _tariffe ?? const <Map<String, dynamic>>[])
        '${t['id']}': {
          'nome': t['nome'],
          'colore': t['colore'],
          'vendita': t['totale'],
          'iva_inclusa': t['iva_inclusa'],
          // Nota 510 V26: come il box del cliente, tipo di consegna e giorni sotto il nome
          'consegna': scrittaServizio(t, testi.t),
          'picco': scrittaPicco(t, testi.t, (v) => SchermataProfiloState.euro(v, testi.lingua)), // nota 561
          'tempo': t['tempo_consegna'],
        },
    };
    return [
      if (_fornitoriErrore != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(_fornitoriErrore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
        ),
      ElencoServiziFornitori(
        perServizio: _fornitori ?? const {},
        nomi: nomi,
        tuttiIServizi: true,
        attesa: _fornitoriAttesa,
        // Nota 510 V26: «Spedisci» dentro la card del fornitore scelto (la piu' economica se non
        // se n'e' toccata una); la card toccata resta scelta anche nella nuova spedizione (nota 530)
        predefinita: true,
        // Nota 510 V30: con «Genera» spento solo consultazione, niente «Spedisci»
        spedisci: HomeStaff.puoSpedire
            ? (id, scelta) {
                final tariffa =
                    (_tariffe ?? const <Map<String, dynamic>>[]).where((t) => '${t['id']}' == id).firstOrNull;
                if (tariffa != null) _spedisci(tariffa, fornitore: scelta);
              }
            : null,
        // Nota 617 V3: il preventivo si salva (anche per l'occasionale), come nel gestionale
        salva: (id, scelta) {
          final tariffa = (_tariffe ?? const <Map<String, dynamic>>[]).where((t) => '${t['id']}' == id).firstOrNull;
          if (tariffa != null) unTocco(() => _salvaPreventivo(tariffa));
        },
      ),
      if (!HomeStaff.puoSpedire)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(TestiAdmin.t('solo_consultazione'),
              textAlign: TextAlign.center, style: TextStyle(color: Colors.orange.shade700)),
        ),
    ];
  }

  /// I dati sono cambiati: le tariffe mostrate non valgono piu'.
  void _cambiato() {
    if (_tariffe != null || _errore != null || _mancanti.isNotEmpty) {
      setState(() {
        _tariffe = null;
        _tariffaScelta = null;
        _errore = null;
        _mancanti = {};
        _fornitori = null;
        _fornitoriErrore = null;
        _fornitoriAttesa = false;
        _giroFornitori++;
      });
    }
  }

  /// Nota 510 V19: scelta da CAP o Citta': si scrivono tutti e due, e la provincia (nota 725)
  void _localitaScelta(_Luogo luogo, Map<String, dynamic> d, String prefisso, {required bool daCitta}) {
    setState(() {
      luogo.contatto = null;
      _mancanti = {};
    });
    // nota 725 V2: prima si tolgono le tariffe, poi la scelta (che puo' segnare il CAP in rosso)
    _cambiato();
    _accordi[prefisso]!.scelta(d, daCitta: daCitta);
  }

  /// Nota 550: CAP e citta' non restano mai in disaccordo (regola comune: AccordoCapCitta)
  late final Map<String, AccordoCapCitta> _accordi = {
    for (final (prefisso, luogo) in [('p', _partenza), ('a', _arrivo)])
      prefisso: AccordoCapCitta(
          cap: luogo.cap,
          citta: luogo.citta,
          provincia: luogo.provincia, // nota 725
          pubblico: widget.pubblico,
          nazione: () => '${luogo.nazione?['codice'] ?? ''}',
          testoNonTrovato: () => Testi.di(context).t('cap_non_trovato'), // nota 725 V5
          sbagliati: (messaggio, campo) => setState(() {
                _mancanti = {'${prefisso}_$campo'};
                _errore = messaggio;
              })),
  };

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
      luogo.mettiProvincia(scelto['provincia_op']); // nota 725
      luogo.contatto = scelto;
      _mancanti = {};
    });
    _cambiato();
  }

  /// «Spedisci» su una tariffa: Nuova spedizione con i dati del preventivo gia' scritti
  /// Nota 530 V2: differenza lorda fra la card scelta e la piu' economica del servizio
  /// (calcolaRicaricoFornitore del gestionale, lo stesso «+€ sul totale» delle card)
  num _ricaricoCard(String servizioId, Map<String, dynamic> scelta) {
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    final prezzi = [
      for (final c in ((_fornitori?[servizioId] as List?) ?? const []).whereType<Map>())
        if (n(c['prezzo']) > 0) n(c['prezzo'])
    ];
    if (prezzi.isEmpty) return 0;
    final minimo = prezzi.reduce((a, b) => a < b ? a : b);
    // Nota 623: regola 621 V2 sul totale del servizio (come la nuova spedizione e il gestionale)
    final totale = n((_tariffe ?? const <Map<String, dynamic>>[]).where((t) => '${t['id']}' == servizioId).firstOrNull?['totale']);
    // Nota 623 V2: sui servizi Point resta la differenza di costo
    return ElencoServiziFornitori.ricaricoPer(servizioId, totale, minimo, n(scelta['prezzo']));
  }

  /// Nota 623: [costo della card piu' economica, costo della card scelta]
  List<num>? _costiCard(String servizioId, Map<String, dynamic> scelta) {
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    final prezzi = [
      for (final c in ((_fornitori?[servizioId] as List?) ?? const []).whereType<Map>())
        if (n(c['prezzo']) > 0) n(c['prezzo'])
    ];
    if (prezzi.isEmpty || n(scelta['prezzo']) <= 0) return null;
    return [prezzi.reduce((a, b) => a < b ? a : b), n(scelta['prezzo'])];
  }

  void _spedisci(Map<String, dynamic> tariffa, {Map<String, dynamic>? fornitore}) {
    Map<String, dynamic> lato(_Luogo l) => {
          'codice_nazione': l.nazione?['codice'],
          'cap': l.cap.text.trim(),
          'citta': l.citta.text.trim(),
          'provincia': l.provincia.text.trim().toUpperCase(), // nota 725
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
              if (fornitore != null) 'fornitore': fornitore, // nota 530 (staff)
              // Nota 530 V2: la differenza lorda sulla card piu' economica del servizio, come il box
              if (fornitore != null) 'fornitore_ricarico': _ricaricoCard('${tariffa['id']}', fornitore),
              // Nota 623: i due costi, per la regola 621 V2 del server all'invio
              if (fornitore != null) 'fornitore_costi': _costiCard('${tariffa['id']}', fornitore),
              'residenziale': _residenziale,
            })));
  }

  /// Nota 617 V3 (staff): salva il preventivo nel gestionale (/cliente/api/salva_preventivo per
  /// conto del cliente scelto in «Societa'», o dell'occasionale), col servizio scelto e tutti i
  /// servizi calcolati. Prima l'app non aveva nessun «Salva» e il server non apriva quell'indirizzo.
  int? _preventivoId;

  Future<void> _salvaPreventivo(Map<String, dynamic> tariffa) async {
    final calcolo = _ultimoCalcolo;
    if (calcolo == null) return;
    String v(dynamic x) => x == null ? '' : '$x'.trim();
    Map<String, dynamic> lato(String pre, _Luogo l) {
      final c = l.contatto ?? const <String, dynamic>{};
      return {
        '${pre}_citta': l.citta.text.trim(),
        '${pre}_cap': l.cap.text.trim(),
        '${pre}_nazione': v(l.nazione?['nome']),
        '${pre}_codice_nazione': v(l.nazione?['codice']),
        '${pre}_societa': v(c['societa_op']),
        '${pre}_indirizzo': v(c['indirizzo_op']),
        '${pre}_contatto': v(c['contatto'] ?? c['resp_settore_op']),
        // Nota 725: la provincia del campo (prima solo quella del contatto)
        '${pre}_provincia': l.provincia.text.trim().isNotEmpty ? l.provincia.text.trim().toUpperCase() : v(c['provincia_op']),
        '${pre}_telefono': v(c['telefono_op']),
        '${pre}_email': v(c['email_op']),
        if (c['tipo'] == 'contatto' && c['id'] != null) '${pre}_contatto_id': c['id'],
      };
    }

    setState(() => _attesa = true);
    try {
      final r = await Api.salvaPreventivo({
        ...lato('mitt', _partenza),
        ...lato('dest', _arrivo),
        'residenziale': _residenziale,
        'colli': calcolo['colli'],
        'servizio_id': tariffa['id'],
        'servizio_nome': tariffa['nome'],
        'tariffa_base': tariffa['tariffa'] ?? tariffa['nolo'] ?? 0,
        'tutti_servizi': [
          for (final t in _tariffe ?? const <Map<String, dynamic>>[])
            {'id': t['id'], 'nome': t['nome'], 'colore': t['colore'], 'tariffa_base': t['tariffa'] ?? t['nolo'] ?? 0}
        ],
        if (_preventivoId != null) 'preventivo_id': _preventivoId,
      });
      _preventivoId = (r['preventivo_id'] as num?)?.toInt() ?? _preventivoId;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(TestiAdmin.t('preventivo_salvato').replaceAll('{n}', '${_preventivoId ?? ''}'))));
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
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
          // nota 434 V50 V35: titoli verdi piu' marcati
          Expanded(child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 16))),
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
            // nota 434 V50 V36: testo grande come negli altri campi
            child: Text(nazione == null ? '' : '${nazione['nome']} (${nazione['codice']})',
                style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
        const SizedBox(height: 12),
        // Nota 725: Citta' su una riga, poi CAP e Provincia sulla stessa riga, come nella spedizione
        IndirizzoGoogle(
          controller: luogo.citta,
          codiceNazione: '${nazione?['codice'] ?? ''}',
          localita: true,
          pubblico: widget.pubblico,
          // Nota 550: dopo il CAP solo le citta' di quel CAP
          cap: _accordi[prefisso]!.capFiltro,
          scelto: (d) => _localitaScelta(luogo, d, prefisso, daCitta: true),
          campo: (controller, focus) => TextField(
            controller: controller,
            focusNode: focus,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              luogo.contatto = null;
              _cambiato();
            },
            decoration: _decorazione(testi.t('citta'), '${prefisso}_citta'),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Nota 373 V18: CAP come nel gestionale (obbligatorio con formato, o niente se la nazione non lo ha)
            if (CampoCap.serve(nazione)) ...[
              Expanded(
                // Nota 510 V19: CAP e Citta' coi suggerimenti di Google, come nel gestionale
                child: IndirizzoGoogle(
                  controller: luogo.cap,
                  codiceNazione: '${nazione?['codice'] ?? ''}',
                  localita: true,
                  pubblico: widget.pubblico,
                  scelto: (d) => _localitaScelta(luogo, d, prefisso, daCitta: false),
                  campo: (controller, focus) => AvvisoCap(avviso: _accordi[prefisso]!.avviso, child: CampoCap(
                    controller: controller,
                    focus: focus,
                    nazione: nazione,
                    decorazione: _decorazione(testi.t('cap'), '${prefisso}_cap'),
                    cambiato: () {
                      luogo.contatto = null;
                      _cambiato();
                      _accordi[prefisso]!.capScritto();
                    },
                  )),
                ),
              ),
              const SizedBox(width: 8),
            ] else
              const Spacer(),
            // Nota 725: provincia come nella spedizione (2 lettere in Italia, 3 altrove), non obbligatoria
            SizedBox(
              width: 96,
              child: TextField(
                controller: luogo.provincia,
                maxLength: _italia(luogo) ? 2 : 3,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                // scritta a mano non e' piu' quella del contatto della rubrica
                onChanged: (_) => luogo.contatto = null,
                decoration: _decorazione(testi.t('prov'), '${prefisso}_provincia').copyWith(counterText: ''),
              ),
            ),
          ],
        ),
        AvvisoCapScritta(avviso: _accordi[prefisso]!.avviso), // nota 725 V3
      ],
    );
  }

  bool _italia(_Luogo l) => '${l.nazione?['codice'] ?? ''}'.toUpperCase() == 'IT';

  // nota 434 V50 V35: l'unita' sta nell'etichetta, niente «cm» dentro il campo
  Widget _numeroCampo(TextEditingController c, String etichetta, String campo) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _cambiato(),
        decoration: servizioDecorazioneMisura(_decorazione(etichetta, campo)),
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
              Expanded(
                  child: Text('${testi.t('collo')} ${i + 1}',
                      style: TextStyle(color: context.colori.testo, fontWeight: FontWeight.w600, fontSize: 16))),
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
                // nota 434 V50 V35: peso e misure su una sola riga, quattro caselle
                Row(
                  children: [
                    Expanded(child: _numeroCampo(c.peso, testi.t('peso_kg_breve'), 'peso_$i')),
                    const SizedBox(width: 8),
                    Expanded(child: _numeroCampo(c.lunghezza, testi.t('lung_cm'), '')),
                    const SizedBox(width: 8),
                    Expanded(child: _numeroCampo(c.larghezza, testi.t('larg_cm'), '')),
                    const SizedBox(width: 8),
                    Expanded(child: _numeroCampo(c.altezza, testi.t('alt_cm'), '')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Nota 434 V50 V35: la card del servizio comune alla fase 4 della nuova spedizione
  Widget _tariffa(Testi testi, Map<String, dynamic> t) {
    final scelta = _tariffaScelta != null && _tariffaScelta == t['id'];
    return ServizioCard(
      nome: '${t['nome'] ?? ''}',
      colore: StrisciaServizio.daTesto(t['colore']),
      prezzo: SchermataProfiloState.euro((t['totale'] as num?) ?? 0, testi.lingua),
      testoIva: t['iva_inclusa'] == true ? testi.t('iva_inclusa') : null,
      areaRemota: scrittaAreaRemota(t, testi.t),
      picco: scrittaPicco(t, testi.t, (v) => SchermataProfiloState.euro(v, testi.lingua)),
      scelto: scelta,
      onTap: () => setState(() => _tariffaScelta = scelta ? null : t['id'] as int?),
      testoSpedisci: testi.t('spedisci'),
      // Nota 464 V7: scritta sotto il nome e tempo di consegna, decisi dal server
      sottotitolo: scrittaServizio(t, testi.t),
      tempo: t['tempo_consegna'] as String?,
      // Nota 434 V28: senza account si spedisce e si paga con la carta
      onSpedisci: () => widget.pubblico ? unTocco(() => _spedisciOspite(t)) : _spedisci(t),
      // Nota 510 V30: lo staff con «Genera» spento consulta soltanto
      conSpedisci: !(_preventivoStaff && !HomeStaff.puoSpedire),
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
            // Nota 510 V8: staff, il cliente per cui si fa il preventivo
            // Nota 550: la Società si cambia anche se il preventivo e' partito da un contatto
            RigaSocietaStaff(cambiato: _clienteCambiato),
            _titolo(testi.t('partenza'), rubrica: widget.pubblico ? null : () => _dallaRubrica(_partenza)),
            _luogo(testi, _partenza, 'p'),
            // Nota 373 V18: inverte partenza e arrivo
            Center(
              // nota 373 V23: senza bordo
              child: TextButton.icon(
                style: TextButton.styleFrom(
                    foregroundColor: Stile.verdeTesto, textStyle: const TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w600)),
                icon: const Icon(Icons.swap_vert),
                label: Text(testi.t('inverti')),
                onPressed: _inverti,
              ),
            ),
            _titolo(testi.t('arrivo'), rubrica: widget.pubblico ? null : () => _dallaRubrica(_arrivo)),
            _luogo(testi, _arrivo, 'a'),
            // Nota 434 V6: azienda o privato, come nella nuova spedizione (cambia il prezzo).
            // Nota 434 V50 V35: spazi uguali (24) sopra, e sopra e sotto Documenti/Merce
            const SizedBox(height: 8),
            Text(testi.t('destinatario_e'),
                style: TextStyle(color: _mancanti.contains('residenziale') ? Stile.rosso : Stile.grigio, fontSize: 13)),
            Row(children: [
              for (final (valore, chiave) in [(0, 'azienda'), (1, 'privato')])
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ServizioRadio<int>(
                      valore: valore,
                      gruppo: _residenziale,
                      testo: testi.t(chiave),
                      onChanged: (v) {
                        setState(() => _residenziale = v);
                        _cambiato();
                      },
                    ),
                  ),
                ),
            ]),
            // Nota 434 V22 (proposta V16)
            Text(testi.t('prezzo_azienda_privato'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
            const SizedBox(height: 24),
            ServizioSceltaDueVoci(
              key: _chiaveTipo,
              sinistra: testi.t('documenti'),
              destra: testi.t('merce'),
              scelta: _tipologia == null ? null : _tipologia == _tipologiaDocumenti,
              errore: _mancanti.contains('tipologia'),
              onScelta: (documenti) {
                setState(() {
                  _tipologia = documenti ? _tipologiaDocumenti : _tipologiaPacco;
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
            const SizedBox(height: 14),
            for (var i = 0; i < _colli.length; i++) _collo(testi, i),
            // nota 434 V50 V35: «+ Aggiungi collo» solo scritta verde
            ServizioAggiungiCollo(
              testo: testi.t('aggiungi_collo'),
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
            const SizedBox(height: 16),
            // nota 434 V50 V35: Calcola verde in rilievo, tutta larghezza
            PulsanteInRilievo(
              onPressed: _attesa || occupato ? null : () => unTocco(_calcola),
              altezza: 48,
              child: _attesa || occupato
                  ? const SizedBox(
                      height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(testi.t('calcola'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            if (_errore != null) ...[
              const SizedBox(height: 16),
              Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
            ],
            if (_tariffe != null && _tariffe!.isNotEmpty) ...[
              const SizedBox(height: 12),
              KeyedSubtree(key: _chiaveTariffe, child: _titolo(testi.t('tariffe'))),
              if (_preventivoStaff) ..._elencoStaff(testi) else for (final t in _tariffe!) _tariffa(testi, t),
              // Nota 434 V7: senza accesso valgono i prezzi pubblici. Nota 434 V20: niente pulsante unico
              // sotto (si spedisce dal box toccato); «Accedi» e' nel menu in basso
              if (widget.pubblico) ...[
                const SizedBox(height: 12),
                Text(testi.t('prezzi_pubblici'), textAlign: TextAlign.center,
                    style: TextStyle(color: Stile.grigio, fontSize: 12)),
              ],
              // Nota 434 V20: «Nuovo preventivo» riapre il preventivo da capo
              const SizedBox(height: 14),
              // nota 434 V50 V35: bordo e scritta verdi
              ServizioPulsanteBordo(
                testo: testi.t('nuovo_preventivo'),
                onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => SchermataPreventivo(pubblico: widget.pubblico))),
              ),
            ],
          ]),
        ),
      ),
      ),
    );
  }
}
