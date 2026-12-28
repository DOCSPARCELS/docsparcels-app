import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../admin/fornitori.dart' show ElencoServiziFornitori;
import '../admin/home_staff.dart';
import '../admin/per_cliente.dart';
import '../admin/testi_admin.dart';
import '../servizi/api.dart';
import '../widget/primo_mancante.dart';
import '../widget/avviso_cellulare.dart';
import '../stile.dart';
import '../widget/calendario_ritiro.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/riquadro_bonifico.dart';
import '../widget/scelta_nazione.dart';
import '../widget/striscia_servizio.dart';
import 'entrata.dart';
import 'pagamento_carta.dart';
import 'profilo.dart';
import '../widget/accordo_cap_citta.dart';
import '../widget/campo_cap.dart';
import '../widget/codice_contatto.dart';
import '../widget/indirizzo_google.dart';
import '../widget/misura_scatola.dart';
import '../widget/pulisci_campi.dart';
import '../widget/sezione_dogana.dart';
import '../widget/avvisi_ritiro.dart';
import '../widget/pulsanti.dart';
import '../widget/sigla_provincia.dart';
import '../widget/servizio_card.dart';
import '../widget/spedizioni_card.dart';
import '../widget/avviso_cap.dart';

/// Nuova spedizione del cliente (nota 367 V2): la stessa richiesta dell'area cliente web.
/// Un passo alla volta: mittente, destinatario, colli, servizio, ritiro, riepilogo e invio.
/// La bozza si salva sul server a ogni passo, quindi si ritrova anche sul sito.
class SchermataNuovaSpedizione extends StatefulWidget {
  const SchermataNuovaSpedizione({super.key, this.bozzaId, this.daPreventivo, this.riepilogo = false});

  /// Bozza da riprendere (da «Le mie spedizioni», nota 368); null = spedizione nuova
  final int? bozzaId;

  /// Nota 632 (staff): la bozza dell'app si apre sul riepilogo, come l'incompleta: si tocca la
  /// sezione, si corregge, «Torna al riepilogo», poi Salva o Genera
  final bool riepilogo;

  /// Nota 373 V11: dati del Preventivo veloce («Spedisci»): {mitt, dest} ognuno con
  /// codice_nazione, cap, citta e l'eventuale contatto della rubrica; documenti, colli, servizio_id.
  final Map<String, dynamic>? daPreventivo;

  /// Contatto della rubrica -> campi di mittente o destinatario
  static Map<String, dynamic> campiDaRubrica(Map<String, dynamic> c) => {
        'societa': c['societa_op'],
        'contatto': c['contatto'] ?? c['resp_settore_op'], // nota 617 V3: scheda del gestionale
        'indirizzo': c['indirizzo_op'],
        'cap': c['cap_op'],
        'citta': c['citta_op'],
        'provincia': c['provincia_op'],
        'telefono': c['telefono_op'],
        'email': c['email_op'],
      };

  @override
  State<SchermataNuovaSpedizione> createState() => _SchermataNuovaSpedizioneState();
}

/// Mittente o destinatario.
class _Sezione {
  final societa = TextEditingController();
  final contatto = TextEditingController();
  final indirizzo = TextEditingController();
  final cap = TextEditingController();
  final citta = TextEditingController();
  final provincia = TextEditingController();
  final telefono = TextEditingController();
  final email = TextEditingController();
  /// Nota 488: «No, correggo» delle 9 cifre riporta qui il cursore
  final focusTelefono = FocusNode();
  Map<String, dynamic>? nazione;

  /// Codice del contatto della rubrica da cui viene; null se scritta a mano o ritoccata.
  String? codiceRubrica;
  bool salvaInRubrica = false;

  /// Nota 434 V21: contatto della rubrica da cui e' partita la sezione (resta anche se la si ritocca),
  /// con i valori di allora: se il cliente completa i dati si aggiorna lui, non se ne crea un altro
  int? idRubrica;
  Map<String, String> valoriRubrica = {};
  bool aggiornaContatto = false;

  /// Campi della sezione con la chiave della scheda contatto
  Map<String, String> get perScheda => {
        'societa_op': societa.text.trim(),
        'resp_settore_op': contatto.text.trim(),
        'indirizzo_op': indirizzo.text.trim(),
        'cap_op': cap.text.trim(),
        'citta_op': citta.text.trim(),
        'provincia_op': provincia.text.trim().toUpperCase(),
        'telefono_op': telefono.text.trim(),
        'email_op': email.text.trim().toLowerCase(),
      };

  /// Campi cambiati rispetto al contatto della rubrica
  Map<String, String> get cambiati =>
      {for (final e in perScheda.entries) if ((valoriRubrica[e.key] ?? '') != e.value) e.key: e.value};

  void dimenticaRubrica() {
    codiceRubrica = null;
    idRubrica = null;
    valoriRubrica = {};
    aggiornaContatto = false;
  }

  List<TextEditingController> get campi => [societa, contatto, indirizzo, cap, citta, provincia, telefono, email];

  void compila(Map<String, dynamic> c, Map<String, dynamic>? naz) {
    societa.text = '${c['societa'] ?? ''}';
    contatto.text = '${c['contatto'] ?? ''}';
    indirizzo.text = '${c['indirizzo'] ?? ''}';
    cap.text = '${c['cap'] ?? ''}';
    citta.text = '${c['citta'] ?? ''}';
    provincia.text = '${c['provincia'] ?? ''}';
    telefono.text = '${c['telefono'] ?? ''}';
    email.text = '${c['email'] ?? ''}'.toLowerCase();
    nazione = naz;
  }

  /// Nota 434 V24: come e_italia del gestionale (codice IT/ITA o nome Italia)
  bool get italia =>
      const {'IT', 'ITA'}.contains('${nazione?['codice'] ?? ''}'.toUpperCase()) ||
      const {'italia', 'italy'}.contains('${nazione?['nome'] ?? ''}'.toLowerCase());

  void dispose() {
    for (final c in campi) {
      c.dispose();
    }
    focusTelefono.dispose();
  }
}

class _Collo {
  final peso = TextEditingController();
  final lunghezza = TextEditingController();
  final larghezza = TextEditingController();
  final altezza = TextEditingController();
  int? imballaggio;

  void dispose() {
    for (final c in [peso, lunghezza, larghezza, altezza]) {
      c.dispose();
    }
  }
}

const _passi = 6;
const _serviziPoint = {14, 810, 811, 812, 813, 814};

class _SchermataNuovaSpedizioneState extends State<SchermataNuovaSpedizione> {
  int _passo = 0;
  bool _attesa = true;
  // Nota 739 V2: un tocco, un passo. _occupato si accende al tocco, prima di controlli e
  // chiamate al server: un secondo tocco mentre il primo lavora non parte (prima «Avanti» si
  // spegneva solo dopo il controllo del server, e un doppio tocco saltava la pagina dei colli)
  bool _occupato = false;
  bool get _impegnato => _attesa || _occupato;
  String? _errore;
  Set<String> _mancanti = {};

  Map<String, dynamic> _dati = {};
  List<Map<String, dynamic>> _nazioni = [];
  Set<String> _ue = {};
  Map<String, dynamic> _territori = {};
  List<Map<String, dynamic>>? _rubrica;

  final _mitt = _Sezione();
  final _dest = _Sezione();
  final List<_Collo> _colli = [_Collo()];
  final _descrizione = TextEditingController();

  /// Nota 434 V29: dogana della merce fuori UE (prima si mandava al computer)
  final _dogana = DatiDogana();

  /// Nota 434 V6: assicurazione come sul sito: valore in euro sulla merce, «E» (copertura) sui documenti
  final _assicurazione = TextEditingController();
  bool _coperturaDocumenti = false;

  String get _assicurazionePerServer => _documenti
      ? (_coperturaDocumenti ? 'E' : '')
      : _assicurazione.text.replaceAll('€', '').replaceAll(' ', '').replaceAll(',', '.').trim();
  bool _documenti = false;

  /// Nota 434 V21: all'apertura non e' scelto ne' «Documenti» ne' «Merce»
  bool _tipoScelto = false;

  /// Nota 434 V31: la scelta Documenti/Merce, dove porta l'avviso dell'imballaggio
  final _chiaveTipo = GlobalKey();

  /// Nota 434 V24: bozza inviata o aperta dall'ufficio: solo da guardare, con la scritta del sito
  String? _solaLettura;
  int? _residenziale; // 0 azienda, 1 privato
  // Nota 436 V3: la data della spedizione non si sceglie e non dipende dal ritiro. E' il primo
  // giorno utile calcolato dal server con la regola del gestionale (prima_data_lavorativa:
  // oggi, dalle 11 il giorno lavorativo dopo, mai sabato o domenica)
  String? _primaData; // AAAA-MM-GG
  // Nota 436 V5: festivi (AAAA-MM-GG) che il giorno del ritiro non puo' avere, dal server
  Set<String> _festivi = {};
  String? _ultimoRitiro; // nota 648 V3: ultimo giorno prenotabile, dal server
  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String? get _dataSpedizione => _primaData;

  List<Map<String, dynamic>>? _servizi;
  Map<String, dynamic>? _servizio;
  Map<String, dynamic>? _puntoMittente;
  Map<String, dynamic>? _puntoDestinazione;

  bool? _ritiro;
  String? _ritiroData;
  final Map<String, String> _orari = {
    'ritiro_ora_mattino_dalle': '09:00',
    'ritiro_ora_mattino_alle': '13:00',
    'ritiro_ora_pomeriggio_dalle': '14:00',
    'ritiro_ora_pomeriggio_alle': '18:00',
    'ritiro_ora_pronti_dalle': '09:00',
  };
  final _puntoRitiro = TextEditingController();
  final _noteRitiro = TextEditingController();

  int? _bozzaId;
  String? _mos;
  Map<String, dynamic>? _prezzo;
  Map<String, dynamic>? _pagamento;
  String? _metodo;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  @override
  void dispose() {
    for (final a in _accordi.values) {
      a.dispose();
    }
    _mitt.dispose();
    _dest.dispose();
    _dogana.dispose();
    for (final c in _colli) {
      c.dispose();
    }
    for (final c in [_descrizione, _assicurazione, _puntoRitiro, _noteRitiro]) {
      c.dispose();
    }
    super.dispose();
  }

  Testi get _t => Testi.di(context);

  // ------------------------------------------------------------------ dati

  Future<void> _carica() async {
    try {
      final risultati = await Future.wait([Api.datiNuovaSpedizione(), Api.nazioni(), Api.nazioniUe()]);
      if (!mounted) return;
      _dati = risultati[0] as Map<String, dynamic>;
      _nazioni = risultati[1] as List<Map<String, dynamic>>;
      final ue = risultati[2] as ({Set<String> codici, Map<String, dynamic> territori, Set<String> festivi});
      _ue = ue.codici;
      _territori = ue.territori;
      final m = (_dati['mittente'] as Map?)?.cast<String, dynamic>() ?? {};
      _mitt.compila(m, _nazione('${m['codice_nazione'] ?? ''}'));
      _mitt.codiceRubrica = '${_dati['codice_cliente'] ?? ''}';
      _dest.nazione = _nazione('IT');
      _primaData = '${_dati['prima_data_spedizione'] ?? ''}';
      _ultimoRitiro = '${_dati['ultima_data_ritiro'] ?? ''}';
      _festivi = ((_dati['festivi'] as List?) ?? []).map((g) => '$g').toSet();
      // Nota 452: orari e punto di ritiro della scheda del cliente, come nell'area admin
      // (una bozza ripresa li sovrascrive con i suoi, se li ha)
      final abituale = (_dati['ritiro_abituale'] as Map?)?.cast<String, dynamic>() ?? {};
      for (final chiave in _orari.keys.toList()) {
        final ora = '${abituale[chiave] ?? ''}';
        if (RegExp(r'^\d{2}:\d{2}').hasMatch(ora)) _orari[chiave] = ora.substring(0, 5);
      }
      if ('${abituale['ritiro_punto'] ?? ''}'.trim().isNotEmpty) _puntoRitiro.text = '${abituale['ritiro_punto']}'.trim();
      // Nota 434 V21: nessun imballaggio gia' scelto
      if (widget.daPreventivo != null) {
        _compilaDaPreventivo(widget.daPreventivo!);
        _mancanti = _controllaSezione('mitt', _mitt);
      }
      if (widget.bozzaId != null) _compilaDaBozza(await Api.datiBozza(widget.bozzaId!));
      if (!mounted) return;
      if (widget.riepilogo && Api.staff && widget.bozzaId != null && _solaLettura == null) {
        await _preparaRiepilogo();
        if (!mounted) return;
      }
      setState(() => _attesa = false);
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Bozza ripresa: si riparte dal primo passo con i dati gia' scritti. Servizio e punti si
  /// rifanno al passo del servizio, come per una spedizione nuova.
  void _compilaDaBozza(Map<String, dynamic> dati) {
    final b = (dati['bozza'] as Map?)?.cast<String, dynamic>() ?? {};
    _bozzaLetta = b;
    String v(String chiave) => '${b[chiave] ?? ''}'.trim();
    Map<String, dynamic> sezione(String pre) => {
          for (final campo in ['societa', 'contatto', 'indirizzo', 'cap', 'citta', 'provincia', 'telefono', 'email'])
            campo: v('${pre}_$campo'),
        };
    _bozzaId = widget.bozzaId;
    _mos = v('mos').isEmpty ? null : v('mos');
    _solaLettura = v('sola_lettura').isEmpty ? null : v('sola_lettura');
    if (v('mitt_societa').isNotEmpty || v('mitt_indirizzo').isNotEmpty) {
      _mitt.compila(sezione('mitt'), _nazione(v('mitt_codice_nazione')) ?? _mitt.nazione);
      _mitt.codiceRubrica = v('mitt_codice_rubrica').isEmpty ? null : v('mitt_codice_rubrica');
    }
    _dest.compila(sezione('dest'), _nazione(v('dest_codice_nazione')) ?? _nazione('IT'));
    _dest.codiceRubrica = v('dest_codice_rubrica').isEmpty ? null : v('dest_codice_rubrica');
    _descrizione.text = v('descrizione_contenuto');
    _dogana.compila(((dati['articoli_doganali'] as List?) ?? []).cast<Map<String, dynamic>>(), v('motivo_esportazione'));
    // Nota 434 V6: assicurazione della bozza
    _coperturaDocumenti = v('copertura_documenti') == '1';
    final assicurato = double.tryParse(v('valore_assicurato')) ?? 0;
    _assicurazione.text = assicurato > 0 ? _numeroLingua(assicurato, decimali: 0) : '';
    // la scelta azienda/privato sta in residenziale_radio; «residenziale» e' l'importo
    final res = int.tryParse(v('residenziale_radio'));
    _residenziale = res == null ? null : (res == 1 ? 1 : 0);
    final colli = ((dati['colli'] as List?) ?? []).cast<Map<String, dynamic>>();
    if (colli.isNotEmpty) {
      final docs = _tipologia('DOCS');
      _documenti = docs != null && colli.first['tipologia'] == docs;
      _tipoScelto = true;
      for (final c in _colli) {
        c.dispose();
      }
      _colli
        ..clear()
        ..addAll(colli.map((c) {
          String n(dynamic x) {
            final numero = x is num ? x : num.tryParse('$x');
            if (numero == null || numero == 0) return '';
            return numero == numero.roundToDouble() ? numero.toStringAsFixed(0) : '$numero'.replaceAll('.', ',');
          }
          final collo = _Collo()
            ..imballaggio = c['imballaggio'] as int? ?? _imballaggioPredefinito();
          collo.peso.text = n(c['peso']);
          collo.lunghezza.text = n(c['lunghezza']);
          collo.larghezza.text = n(c['larghezza']);
          collo.altezza.text = n(c['altezza']);
          return collo;
        }));
    }
    final scelta = v('ritiro_scelta').toLowerCase();
    if (scelta == 'si' || scelta == 'no') _ritiro = scelta == 'si';
    if (v('ritiro_data').length >= 10) _ritiroData = v('ritiro_data').substring(0, 10);
    // Nota 434 V6: data di ritiro ormai passata nella bozza: si propone la prima data valida
    if (_ritiroData != null && _primaData != null && _ritiroData!.compareTo(_primaData!) < 0) {
      _ritiroData = _primaData;
    }
    for (final chiave in _orari.keys.toList()) {
      if (RegExp(r'^\d{2}:\d{2}').hasMatch(v(chiave))) _orari[chiave] = v(chiave).substring(0, 5);
    }
    if (v('ritiro_punto').isNotEmpty) _puntoRitiro.text = v('ritiro_punto'); // nota 452: se vuoto resta quello della scheda
    _noteRitiro.text = v('ritiro_istruzioni_note');
  }

  /// Servizio scelto nel preventivo: si seleziona da solo quando arrivano le tariffe
  int? _servizioVoluto;

  /// Nota 530: «Spedisci» dal preventivo, servizio gia' scelto: dopo i colli si va dritti al
  /// riepilogo (il passo dei servizi si salta); il centro autorizzato e il ritiro si scelgono li'.
  /// Torna false se il servizio non c'e' piu' o se si torna indietro ai servizi.
  bool _rapido = false;

  /// Nota 530 (staff): la card del fornitore scelta nel preventivo.
  /// Nota 530 V2: si salva nella bozza (fornitore e codice del servizio) e il totale del riepilogo
  /// comprende la differenza lorda di costo sulla card piu' economica, come il box del preventivo
  Map<String, dynamic>? _fornitorePreventivo;
  num _ricaricoFornitore = 0;

  /// Nota 530 V2: la bozza ha un fornitore salvato (per toglierlo se si cambia servizio)
  bool _fornitoreNellaBozza = false;

  /// Nota 510 V26 (staff): le card dei fornitori di ogni servizio nel passo 4, come nel
  /// preventivo dello staff (stesso indirizzo del gestionale, senza preventivo_id non salva)
  Map<String, dynamic>? _fornitoriNuova;
  bool _fornitoriNuovaAttesa = false;
  String? _fornitoriNuovaErrore;
  String? _chiaveFornitoriNuova;
  int _giroFornitoriNuova = 0;

  /// Differenza del fornitore che vale adesso (solo staff, servizio del preventivo)
  /// Nota 510 V29: inviando, la spedizione dello staff si genera subito
  bool get _generaAllInvio => Api.staff && HomeStaff.generaSubito && !_fuoriUe && _fornitorePreventivo != null;

  num get _ricaricoAttivo => Api.staff && _fornitorePreventivo != null ? _ricaricoFornitore : 0;

  /// Nota 373 V11: «Spedisci» dal Preventivo veloce. Partenza e arrivo (dalla rubrica, con tutti i
  /// dati, oppure solo nazione, CAP e citta'), documenti o merce, colli e servizio.
  void _compilaDaPreventivo(Map<String, dynamic> p) {
    String v(dynamic x) => x == null ? '' : '$x'.trim();
    void lato(_Sezione s, Map? dati, {required bool mittente}) {
      if (dati == null) return;
      final contatto = (dati['contatto'] as Map?)?.cast<String, dynamic>();
      if (contatto != null) {
        s.compila(SchermataNuovaSpedizione.campiDaRubrica(contatto), _nazione(v(contatto['codice_nazione_op'])));
        s.codiceRubrica = contatto['tipo'] == 'contatto' ? v(contatto['codice']) : null;
        return;
      }
      final codice = v(dati['codice_nazione']);
      final cap = v(dati['cap']);
      final citta = v(dati['citta']);
      // Nota 725: la provincia scritta nel preventivo arriva gia' scritta
      final provincia = v(dati['provincia']).toUpperCase();
      if (cap.isEmpty && citta.isEmpty && (mittente || codice.isEmpty)) return;
      final cambia = !mittente ||
          codice.toUpperCase() != v(s.nazione?['codice']).toUpperCase() ||
          cap != s.cap.text.trim() ||
          citta.toLowerCase() != s.citta.text.trim().toLowerCase() ||
          (provincia.isNotEmpty && provincia != s.provincia.text.trim().toUpperCase());
      if (!cambia) return;
      if (mittente) {
        // un'altra partenza: l'indirizzo del cliente non vale piu'
        s.indirizzo.clear();
        s.provincia.clear();
        s.codiceRubrica = null;
      }
      s.nazione = _nazione(codice) ?? s.nazione;
      s.cap.text = cap;
      s.citta.text = citta;
      s.provincia.text = provincia;
    }

    // Nota 617 V3 (staff, «Spedisci» dalla scheda del contatto): il contatto e' il destinatario,
    // il mittente si scrive (non e' l'indirizzo del cliente, che e' il contatto stesso)
    if (p['mitt_vuoto'] == true) {
      for (final c in [_mitt.societa, _mitt.contatto, _mitt.indirizzo, _mitt.cap, _mitt.citta, _mitt.provincia, _mitt.telefono, _mitt.email]) {
        c.clear();
      }
      _mitt.codiceRubrica = null;
    }
    lato(_mitt, p['mitt'] as Map?, mittente: true);
    lato(_dest, p['dest'] as Map?, mittente: false);
    _documenti = p['documenti'] == true;
    _tipoScelto = p['documenti'] != null;
    // Nota 434 V6: azienda o privato scelto nel preventivo
    final res = p['residenziale'];
    if (res is int) _residenziale = res == 1 ? 1 : 0;
    final colli = ((p['colli'] as List?) ?? []).cast<Map>();
    if (colli.isNotEmpty) {
      for (final c in _colli) {
        c.dispose();
      }
      _colli
        ..clear()
        ..addAll(colli.map((c) {
          // Nota 434 V21: l'imballaggio scelto nel preventivo (sul primo collo), gli altri da scegliere
          final collo = _Collo()..imballaggio = c['imballaggio'] as int?;
          collo.peso.text = v(c['peso']);
          collo.lunghezza.text = v(c['lunghezza']);
          collo.larghezza.text = v(c['larghezza']);
          collo.altezza.text = v(c['altezza']);
          return collo;
        }));
    }
    _servizioVoluto = p['servizio_id'] as int?;
    _rapido = _servizioVoluto != null;
    _fornitorePreventivo = (p['fornitore'] as Map?)?.cast<String, dynamic>();
    _ricaricoFornitore = (p['fornitore_ricarico'] as num?) ?? 0;
    final costi = (p['fornitore_costi'] as List?)?.whereType<num>().toList();
    _costiPreventivo = costi != null && costi.length == 2 ? (costi[0], costi[1]) : null;
  }

  Map<String, dynamic>? _nazione(String codice) =>
      _nazioni.where((n) => '${n['codice']}'.toUpperCase() == codice.toUpperCase()).firstOrNull;

  /// Nota 373 V18: l'Envelope (id 1) compare solo con «Documenti»
  List<Map<String, dynamic>> get _imballaggi => ((_dati['imballaggi'] as List?) ?? [])
      .cast<Map<String, dynamic>>()
      .where((i) => _documenti || i['id'] != 1)
      .toList();

  /// Busta (Envelope) per i documenti, altrimenti il primo imballaggio che non e' una busta
  int? _imballaggioPredefinito() {
    final lista = _imballaggi;
    if (lista.isEmpty) return null;
    if (_documenti) return lista.firstWhere((i) => i['id'] == 1, orElse: () => lista.first)['id'] as int?;
    return lista.firstWhere((i) => i['id'] != 1 && !'${i['nome']}'.toLowerCase().contains('busta'),
        orElse: () => lista.first)['id'] as int?;
  }

  /// Nota 434 V22: peso e misure dell'imballaggio scelto vengono dalla sezione Imballaggi del
  /// gestionale, come nel form dell'ufficio: un valore non indicato svuota il campo
  void _misureImballaggio(_Collo c, int? imballaggio) {
    final dati = ((_dati['imballaggi'] as List?) ?? [])
        .cast<Map<String, dynamic>>()
        .where((i) => i['id'] == imballaggio)
        .firstOrNull;
    if (dati == null) return;
    String n(dynamic v) {
      final numero = v is num ? v : num.tryParse('${v ?? ''}');
      if (numero == null || numero <= 0) return '';
      final testo = numero == numero.roundToDouble() ? numero.toStringAsFixed(0) : '$numero';
      return _t.lingua == 'en' ? testo : testo.replaceAll('.', ',');
    }

    c.peso.text = n(dati['peso']);
    c.lunghezza.text = n(dati['lunghezza']);
    c.larghezza.text = n(dati['larghezza']);
    c.altezza.text = n(dati['altezza']);
    _descrizioneImballaggi('${dati['descrizione_contenuto'] ?? ''}'.trim());
  }

  /// Nota 470 V2: scelto un imballaggio con la descrizione del contenuto (es. «Libri»), la
  /// descrizione della spedizione la prende (regola in [descrizioneDaImballaggi]).
  void _descrizioneImballaggi(String ultima) {
    final testo = descrizioneDaImballaggi(
        [for (final c in _colli) c.imballaggio], ((_dati['imballaggi'] as List?) ?? []).cast<Map<String, dynamic>>(), ultima);
    if (testo == null) return;
    _descrizione.text = testo;
    _mancanti.remove('descrizione');
  }

  int? _tipologia(String tipo) => ((_dati['tipologie'] as List?) ?? [])
      .cast<Map<String, dynamic>>()
      .where((t) => t['tipo_spedizione'] == tipo)
      .map((t) => t['id'] as int?)
      .firstOrNull;

  Future<void> _gestisciErrore(ErroreApi e) async {
    if (e.codice == 'chiave_non_valida') {
      await Api.esci();
      if (!mounted) return;
      Navigator.of(context)
          .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
      return;
    }
    if (mounted) setState(() => _errore = e.messaggio ?? _t.errore(e.codice));
  }

  static double _numero(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  String _euro(num? v) => SchermataProfiloState.euro(v ?? 0, _t.lingua);

  /// AAAA-MM-GG -> gg.mm.aa
  static String _data(String? iso) {
    if (iso == null || iso.length < 10) return '';
    return '${iso.substring(8, 10)}.${iso.substring(5, 7)}.${iso.substring(2, 4)}';
  }

  /// Dogana: solo merce con destinazione fuori UE (nota 373 V22: Canarie, Ceuta e Melilla dal CAP)
  bool get _fuoriUe =>
      !_documenti && Api.fuoriUe('${_dest.nazione?['codice'] ?? ''}', _dest.cap.text, _ue, _territori);

  Map<String, dynamic> _sezionePerServer(String pre, _Sezione s) => {
        '${pre}_societa': s.societa.text.trim(),
        '${pre}_contatto': s.contatto.text.trim(),
        '${pre}_indirizzo': s.indirizzo.text.trim(),
        '${pre}_cap': s.cap.text.trim(),
        '${pre}_citta': s.citta.text.trim(),
        '${pre}_provincia': s.provincia.text.trim().toUpperCase(),
        '${pre}_nazione': '${s.nazione?['nome'] ?? ''}',
        '${pre}_codice_nazione': '${s.nazione?['codice'] ?? ''}',
        '${pre}_telefono': s.telefono.text.trim(),
        '${pre}_email': s.email.text.trim().toLowerCase(),
        '${pre}_codice_rubrica': s.codiceRubrica ?? '',
      };

  List<Map<String, dynamic>> get _colliPerServer => [
        for (final c in _colli)
          {
            'tipologia': _tipologia(_documenti ? 'DOCS' : 'PKG'),
            'imballaggio': c.imballaggio,
            'peso': _numero(c.peso),
            'lunghezza': _numero(c.lunghezza),
            'larghezza': _numero(c.larghezza),
            'altezza': _numero(c.altezza),
          }
      ];

  Map<String, dynamic> _bozzaPerServer() => {
        'spedizione_id': _bozzaId,
        ..._sezionePerServer('mitt', _mitt),
        ..._sezionePerServer('dest', _dest),
        'colli': _colliPerServer,
        if (_fuoriUe) ..._dogana.perServer(),
        'descrizione_contenuto': _descrizione.text.trim(),
        'residenziale': _residenziale,
        'assicurazione': _assicurazionePerServer, // nota 434 V6
        'data_spedizione': _dataSpedizione,
        'servizio_id': _servizio?['id'],
        'agenzia_point_mittente': _puntoMittente == null ? '' : jsonEncode(_puntoMittente),
        'agenzia_point_destinazione': _puntoDestinazione == null ? '' : jsonEncode(_puntoDestinazione),
        'ritiro_scelta': _ritiro == null ? '' : (_ritiro! ? 'si' : 'no'),
        'ritiro_attivo': _ritiro == true,
        if (_ritiro == true) ...{
          'ritiro_data': _ritiroData,
          ..._orari,
          'ritiro_punto': _puntoRitiro.text.trim(),
          'ritiro_istruzioni_note': _noteRitiro.text.trim(),
        },
      };

  /// Salva la bozza sul server (crea alla prima volta). true se riuscito.
  Future<bool> _salvaBozza() async {
    try {
      final r = await Api.salvaBozza(_bozzaPerServer());
      _bozzaId = r['spedizione_id'] as int? ?? _bozzaId;
      _mos = r['mos'] == null ? _mos : '${r['mos']}';
      _prezzo = (r['prezzo'] as Map?)?.cast<String, dynamic>();
      // Nota 530 V2 (staff): il fornitore scelto nel preventivo si salva nella bozza; se si e'
      // cambiato servizio si toglie. Solo fornitore e codice: non genera niente
      if (Api.staff && _bozzaId != null && (_fornitorePreventivo != null || _fornitoreNellaBozza)) {
        try {
          await Api.fornitoreBozzaStaff(_bozzaId!, _fornitorePreventivo);
          _fornitoreNellaBozza = _fornitorePreventivo != null;
        } on ErroreApi catch (_) {
          // non salvato (es. server non ancora aggiornato): la scelta si toglie, il totale resta
          // quello del listino, come lo salvera' il server; il fornitore si sceglie da «Fornitori»
          _fornitorePreventivo = null;
          _ricaricoFornitore = 0;
        }
      }
      return true;
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
      return false;
    }
  }

  // ------------------------------------------------------------------ controlli

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _snc = RegExp(r'\bs\.?\s*n\.?\s*c\.?(\s|$)', caseSensitive: false);

  /// Sezione con qualcosa gia' scritto (non un destinatario nuovo, ancora vuoto)
  static bool _compilata(_Sezione s) =>
      [s.societa, s.contatto, s.indirizzo, s.cap, s.citta].any((c) => c.text.trim().isNotEmpty);

  Set<String> _controllaSezione(String pre, _Sezione s) {
    final m = <String>{};
    void vuoto(String campo, TextEditingController c) {
      if (c.text.trim().isEmpty) m.add('${pre}_$campo');
    }

    vuoto('societa', s.societa);
    vuoto('contatto', s.contatto);
    vuoto('indirizzo', s.indirizzo);
    vuoto('citta', s.citta);
    vuoto('telefono', s.telefono);
    vuoto('email', s.email);
    if (s.nazione == null) m.add('${pre}_nazione');
    if (s.nazione?['cap_obbligatorio'] != false) vuoto('cap', s.cap);
    if (s.italia) vuoto('provincia', s.provincia);
    if (s.email.text.trim().isNotEmpty && !_email.hasMatch(s.email.text.trim())) m.add('${pre}_email');
    return m;
  }

  bool _mancaCivico(_Sezione s) {
    final testo = s.indirizzo.text.trim();
    return s.italia && testo.isNotEmpty && !RegExp(r'\d').hasMatch(testo) && !_snc.hasMatch(testo);
  }

  /// Controlli del passo corrente; null se si può andare avanti, altrimenti il messaggio.
  String? _controllaPasso() {
    final t = _t;
    switch (_passo) {
      case 0:
      case 1:
        final s = _passo == 0 ? _mitt : _dest;
        _mancanti = _controllaSezione(_passo == 0 ? 'mitt' : 'dest', s);
        if (_mancanti.isNotEmpty) return t.t('errore_campi_mancanti');
        if (_mancaCivico(s)) return t.t('manca_civico');
        return null;
      case 2:
        _mancanti = {
          // Nota 434 V21: tipologia e imballaggio di ogni collo si scelgono (come nel gestionale)
          if (!_tipoScelto) 'tipologia',
          for (var i = 0; i < _colli.length; i++)
            if (_imballaggi.isNotEmpty && _colli[i].imballaggio == null) 'imballaggio_$i',
          for (var i = 0; i < _colli.length; i++)
            if (_numero(_colli[i].peso) <= 0) 'peso_$i',
          // Nota 739 V2: anche le misure, come chiede il server prima di accettare la richiesta
          // (nota 739 punto 1): prima l'app le lasciava vuote e il server la rifiutava
          for (var i = 0; i < _colli.length; i++) ...[
            if (_numero(_colli[i].lunghezza) <= 0) 'lunghezza_$i',
            if (_numero(_colli[i].larghezza) <= 0) 'larghezza_$i',
            if (_numero(_colli[i].altezza) <= 0) 'altezza_$i',
          ],
          if (_descrizione.text.trim().isEmpty) 'descrizione',
          if (_residenziale == null && _puntoDestinazione == null) 'residenziale', // nota 453
        };
        if (_mancanti.contains('tipologia')) return t.t('scegli_documenti_merce');
        if (_mancanti.isNotEmpty) return t.t('errore_campi_mancanti');
        // Nota 434 V29: fuori UE la merce si spedisce anche dall'app, con i dati della dogana
        if (_fuoriUe) {
          _mancanti = _dogana.mancanti();
          if (_mancanti.isNotEmpty) return t.t('errore_campi_mancanti');
        }
        return null;
      case 3:
        if (_servizio == null) return t.t('scegli_servizio');
        final id = _servizio!['id'] as int?;
        if (id == 14 || id == 810) {
          if (_puntoMittente == null) return t.t('scegli_punto');
        }
        if ({14, 811, 812, 813, 814}.contains(id) && _puntoDestinazione == null) return t.t('scegli_punto');
        return null;
      case 4:
        return _controllaRitiro();
    }
    return null;
  }

  /// Passo del ritiro; nota 530: anche dal riepilogo del percorso rapido dal preventivo
  String? _controllaRitiro() {
    final t = _t;
    if (_portaAlPunto) _ritiro = false;
    if (_ritiro == null) return t.t('scegli_ritiro');
    if (_ritiro == true) {
      _mancanti = {
        if (_ritiroData == null) 'ritiro_data',
        if (_puntoRitiro.text.trim().isEmpty) 'ritiro_punto',
      };
      if (_mancanti.isNotEmpty) return t.t('errore_campi_mancanti');
    }
    return null;
  }

  /// Nota 373 V19, stessa regola del preventivo: volumetrico (cm, divisore 5000) oltre 2,5 kg
  /// e almeno 3,5 volte il peso reale -> «Sei sicuro delle misure?»
  Future<bool> _misureConfermate() async {
    final t = _t;
    for (final c in _colli) {
      final vol = _numero(c.lunghezza) * _numero(c.larghezza) * _numero(c.altezza) / 5000;
      final reale = _numero(c.peso);
      if (vol > 2.5 && vol >= reale * 3.5) {
        final kg = vol.toStringAsFixed(1).replaceAll('.', t.lingua == 'en' ? '.' : ',');
        final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
            icon: const Icon(Icons.straighten, color: Stile.verde, size: 40),
            content: Text(t.t('misure_sicuro').replaceAll('{kg}', kg), textAlign: TextAlign.center),
            actions: [
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(d, false), child: Text(t.t('correggi')))),
                const SizedBox(width: 12),
                Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(d, true), child: Text(t.t('si')))),
              ]),
            ],
          ),
        );
        return ok == true;
      }
    }
    return true;
  }

  /// Nota 486 V10/V13, 488 e 617 V3: regola del gestionale (cellulari obbligatori per il servizio,
  /// avvertenza delle 9 cifre) piu' il controllo dell'app sul cellulare del destinatario, che vale
  /// per qualunque servizio. false = ci si ferma (avviso mostrato, si torna al telefono).
  /// Nota 623: [soloMittente] uscendo dal mittente (il destinatario non e' ancora scritto)
  Future<bool> _cellulariOk({bool soloMittente = false}) async {
    var voci = await _cellulariMancanti();
    if (soloMittente) voci = voci.where((m) => m['sezione'] == 'mitt').toList();
    if (!mounted) return false;
    final mancanti = cellulariBloccanti(voci);
    // Nota 486 V13 / 488: 9 cifre, «Si', e' questo» va avanti, «No, correggo» torna sul telefono
    final avvertenze = avvertenzeNuove(voci, _cellulariAvvertiti);
    if (mancanti.isEmpty && avvertenze.isNotEmpty) {
      final si = await confermaNoveCifre(context, avvertenze, titolo: _t.t('attenzione'));
      if (!mounted) return false;
      if (!si) {
        _correggiTelefono('${avvertenze.first['sezione']}');
        return false;
      }
      segnaAvvertiti(avvertenze, _cellulariAvvertiti);
    }
    if (mancanti.isNotEmpty) {
      await mostraAvvisoCellulari(context, mancanti, titolo: _t.t('attenzione'), ok: _t.t('ok')); // nota 486 V11
      if (!mounted) return false;
      final primo = mancanti.first;
      setState(() {
        _mancanti = mancanti.map((m) => '${m['sezione']}_telefono').toSet();
        _passo = primo['sezione'] == 'mitt' ? 0 : 1;
        _errore = '${primo['bordo']}';
        _attesa = false;
      });
      mostraPrimoMancante(context);
      return false;
    }
    return true;
  }

  /// Controlli del passo corrente prima di lasciarlo (Avanti o, nota 632, «Torna al riepilogo»):
  /// campi, provincia, CAP e citta', cellulari, suggerimenti, misure. false = ci si ferma.
  Future<bool> _passoValido() async {
    var errore = _controllaPasso();
    // Nota 632: provincia italiana scritta per intero -> subito la sigla; se non si riconosce ci si ferma
    if (errore == null && (_passo == 0 || _passo == 1)) errore = _provinciaSigla(_passo == 0 ? 'mitt' : 'dest');
    // Nota 468: CAP di un'altra provincia rispetto alla citta' (Roma con 90121): bordo rosso e stop
    if (errore == null && (_passo == 0 || _passo == 1)) {
      final pre = _passo == 0 ? 'mitt' : 'dest';
      final s = _passo == 0 ? _mitt : _dest;
      final citta = s.citta.text.trim(), cap = s.cap.text.trim();
      final esito = await Api.capCittaEsito(citta, cap, '${s.nazione?['codice'] ?? ''}');
      if (esito.errore != null) {
        if (!mounted) return false;
        _mancanti = {'${pre}_cap', '${pre}_citta'};
        // Nota 725 V5: il CAP che non esiste per la citta' (20120 Milano) blocca col suo testo
        errore = esito.nonTrovato
            ? _t.t('cap_non_trovato')
            : _t.t('cap_citta_errore').replaceAll('{cap}', cap).replaceAll('{citta}', citta);
      }
    }
    // Nota 486 V10 / 617 V3: cellulari controllati uscendo dal destinatario e dai servizi
    // (per qualunque servizio); se qualcosa non va si torna al telefono da correggere.
    // Nota 623: anche uscendo dal mittente, e il cellulare del mittente con la stessa regola
    if (errore == null && (_passo == 0 || _passo == 1 || (_passo == 3 && _servizio != null))) {
      if (!await _cellulariOk(soloMittente: _passo == 0)) return false;
    }
    if (!mounted) return false;
    setState(() => _errore = errore);
    if (errore != null) {
      mostraPrimoMancante(context);
      return false;
    }
    // Nota 550 V2: CAP e citta' scritti a mano, senza toccare un suggerimento
    if (_passo == 0 || _passo == 1) {
      if (!await _accordi[_passo == 0 ? 'mitt' : 'dest']!.controlla()) {
        if (mounted) mostraPrimoMancante(context);
        return false;
      }
      if (!mounted) return false;
    }
    // Nota 373 V19: misure sospette (solo un avviso, si puo' confermare)
    if (_passo == 2 && !await _misureConfermate()) return false;
    return mounted;
  }

  /// Nota 632: provincia italiana per intero e riconosciuta -> sigla di 2 lettere scritta subito nel
  /// campo; non riconosciuta -> messaggio (e bordo rosso). All'estero resta com'e'.
  String? _provinciaSigla(String pre) {
    final s = pre == 'mitt' ? _mitt : _dest;
    final testo = s.provincia.text.trim();
    if (!s.italia || testo.isEmpty) return null;
    final sigla = siglaProvincia(testo);
    if (sigla != null) {
      if (s.provincia.text != sigla) s.provincia.text = sigla;
      return null;
    }
    _mancanti = {'${pre}_provincia'};
    return _t.t('provincia_non_riconosciuta').replaceAll('{p}', testo);
  }

  // ------------------------------------------------------------------ nota 632: riepilogo per sezioni

  /// Nota 632: si e' entrati in una sezione toccandola nel riepilogo: in fondo c'e' solo
  /// «Torna al riepilogo» (anche la freccia in alto torna li', con gli stessi controlli)
  bool _dalRiepilogo = false;

  /// Nota 632: la bozza letta (servizio, punti e fornitore salvati), per aprire il riepilogo
  Map<String, dynamic>? _bozzaLetta;

  /// Nota 632: bozza dell'app riaperta dallo staff: si apre il riepilogo, come l'incompleta, col
  /// servizio, i punti e il fornitore salvati; da li' si tocca la sezione da correggere
  Future<void> _preparaRiepilogo() async {
    final b = _bozzaLetta ?? {};
    String v(String k) => '${b[k] ?? ''}'.trim();
    Map<String, dynamic>? punto(String k) {
      try {
        final p = jsonDecode(v(k));
        return p is Map ? p.cast<String, dynamic>() : null;
      } catch (_) {
        return null;
      }
    }

    final pesiOk = _colli.isNotEmpty && _colli.every((c) => _numero(c.peso) > 0);
    _servizioVoluto = int.tryParse(v('servizio_id'));
    if (_tipoScelto && pesiOk && _mitt.nazione != null && _dest.nazione != null) await _calcola();
    _servizioVoluto = null;
    _errore = null;
    if (!mounted) return;
    if (_servizio != null) {
      _puntoMittente = punto('agenzia_point_mittente');
      _puntoDestinazione = punto('agenzia_point_destinazione');
      _chiavePunti = _chiaveDatiPunti();
      await _caricaFornitoriNuova();
      if (!mounted) return;
      // il fornitore salvato nella bozza, se no la card «Scelta» del box (la piu' economica)
      final fornitore = v('fornitore').toLowerCase();
      final codice = v('fornitore_service_code');
      final salvata = fornitore.isEmpty
          ? null
          : ((_fornitoriNuova?['${_servizio!['id']}'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .where((c) =>
                  '${c['fornitore_service_code'] ?? ''}' == codice &&
                  '${c['corriere'] ?? ''}'.toLowerCase().contains(fornitore.split(' ').first))
              .firstOrNull;
      _fornitoreNellaBozza = fornitore.isNotEmpty;
      final card = salvata ?? _cardPredefinita();
      if (card != null) _scegliFornitoreNuova(card);
      await _salvaBozza(); // prezzo del riepilogo
      if (!mounted) return;
    }
    _passo = _passi - 1;
    _mancanti = {};
    _chiavePrezzi = _chiaveCalcolo();
  }

  /// Nota 632: dati da cui dipendono servizi e prezzi (tratta, colli, azienda/privato, assicurazione)
  String _chiaveCalcolo() => '${_chiaveDatiPunti()}|$_residenziale|$_assicurazionePerServer';

  /// Nota 632: dal riepilogo alla sezione toccata (0 mittente, 1 destinatario, 2 colli, 3 servizi, 4 ritiro)
  Future<void> _vaiASezione(int passo) async {
    if (_attesa) return;
    setState(() {
      _dalRiepilogo = true;
      _passo = passo;
      _errore = null;
      _mancanti = passo < 2 ? _controllaSezione(passo == 0 ? 'mitt' : 'dest', passo == 0 ? _mitt : _dest) : {};
    });
    if (passo == 3) {
      if (_servizi == null) {
        setState(() => _attesa = true);
        await _calcola();
        if (mounted) setState(() => _attesa = false);
      }
      if (mounted) _caricaFornitoriNuova();
    }
  }

  /// Nota 632: «Torna al riepilogo»: gli stessi controlli di Avanti; se CAP, citta' o colli sono
  /// cambiati prezzi e card si rifanno (il servizio resta se c'e' ancora), poi la bozza si salva
  Future<void> _tornaAlRiepilogo() async {
    FocusScope.of(context).unfocus();
    final t = _t;
    if (_passo == 3 && _servizio != null && _ruoloPuntoMancante() != null) {
      await _apriPuntoMancante();
      if (!mounted || _ruoloPuntoMancante() != null) return;
    }
    if (!await _passoValido()) return;
    if (_passo == 3 && _servizio == null) {
      setState(() => _errore = t.t('scegli_servizio'));
      return;
    }
    if (Api.staff && _passo == 3 && _fornitorePreventivo == null) {
      final predefinita = _cardPredefinita();
      if (predefinita != null) _scegliFornitoreNuova(predefinita);
    }
    setState(() => _attesa = true);
    if (_passo == 0 || _passo == 1) await _salvaInRubricaSeServe(_passo == 0 ? _mitt : _dest);
    if (_passo <= 2 && _chiavePrezzi != _chiaveCalcolo()) {
      final servizioPrima = _servizio?['id'];
      final stessiDati = _chiavePunti == _chiaveDatiPunti();
      final punti = (_puntoMittente, _puntoDestinazione);
      _servizio = null;
      await _calcola();
      if (!mounted) return;
      _servizio = (_servizi ?? []).where((s) => s['id'] == servizioPrima).firstOrNull;
      _puntoMittente = stessiDati && _servizio != null ? punti.$1 : null;
      _puntoDestinazione = stessiDati && _servizio != null ? punti.$2 : null;
      if (_servizio != null && Api.staff) {
        await _caricaFornitoriNuova();
        if (!mounted) return;
        // la card scelta, se c'e' ancora fra quelle nuove; se no la «Scelta» del box
        final attuale = _fornitorePreventivo != null && _servizioDellaCard(_fornitorePreventivo) != null
            ? _fornitorePreventivo
            : _cardPredefinita();
        if (attuale != null) _scegliFornitoreNuova(attuale);
      }
      if (_servizio == null || _ruoloPuntoMancante() != null) {
        // il servizio non c'e' piu' (o vuole un punto): si sceglie nei Servizi, poi si torna
        setState(() {
          _attesa = false;
          _passo = 3;
          _errore = t.t(_servizio == null ? 'servizio_preventivo_non_disponibile' : 'scegli_punto');
        });
        _caricaFornitoriNuova();
        return;
      }
    }
    final ok = await _salvaBozza();
    if (!mounted) return;
    setState(() {
      _attesa = false;
      if (ok && _errore == null) {
        _passo = _passi - 1;
        _dalRiepilogo = false;
        _mancanti = {};
        _chiavePrezzi = _chiaveCalcolo();
      }
    });
  }

  /// Nota 632: CAP, citta' e colli con cui sono stati calcolati i prezzi del riepilogo
  String? _chiavePrezzi;

  /// Nota 632: prima di Salva o Genera dal riepilogo di una bozza riaperta: la prima sezione
  /// incompleta si apre (col bordo rosso), poi si torna al riepilogo. true = tutto a posto
  bool _sezioniComplete() {
    for (final passo in [0, 1, 2, 3]) {
      final vecchio = _passo;
      _passo = passo;
      var errore = passo == 3 && _servizio == null ? _t.t('scegli_servizio') : _controllaPasso();
      if (errore == null && passo < 2) errore = _provinciaSigla(passo == 0 ? 'mitt' : 'dest');
      _passo = vecchio;
      if (errore != null) {
        final mancanti = _mancanti;
        // Nota 739 V2: il cliente torna alla pagina nel percorso di sempre (con «Avanti», nella
        // sua lingua: «Torna al riepilogo» e' dello staff), coi campi mancanti in rosso
        if (!Api.staff) {
          _apriPaginaMancante(passo, errore, mancanti);
          return false;
        }
        _vaiASezione(passo).then((_) {
          if (mounted) {
            setState(() {
              _errore = errore;
              if (passo < 3) _mancanti = mancanti;
            });
          }
        });
        return false;
      }
    }
    return true;
  }

  /// Nota 739 V2 (cliente): manca qualcosa al momento dell'invio -> la pagina [passo] coi campi
  /// [mancanti] in rosso e il messaggio [errore]; per i servizi si ricalcolano se mancano
  Future<void> _apriPaginaMancante(int passo, String? errore, Set<String> mancanti) async {
    setState(() {
      _dalRiepilogo = false;
      _passo = passo;
      _errore = errore;
      _mancanti = passo < 3 ? mancanti : {};
    });
    if (passo == 3 && _servizi == null) {
      setState(() => _attesa = true);
      try {
        await _calcola();
      } finally {
        if (mounted) setState(() => _attesa = false);
      }
    }
    if (mounted && _errore != null) mostraPrimoMancante(context);
  }

  /// Nota 632: nel riepilogo dello staff ogni parte si tocca per correggerla, con la matita verde
  /// e «Tocca per modificare» in basso a destra, come nella scheda della spedizione
  Widget _toccabile(int passo, Widget figlio) {
    if (!Api.staff || _solaLettura != null) return figlio;
    return InkWell(
      borderRadius: Stile.angoli,
      onTap: _impegnato ? null : () => _vaiASezione(passo),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        figlio,
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            const Icon(Icons.edit, size: 14, color: Stile.verde),
            const SizedBox(width: 4),
            Text(TestiAdmin.t('modifica_sezione'), style: TextStyle(color: Stile.verdeTesto, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  /// Nota 739 V2: esegue l'azione di un pulsante una volta sola. Il pulsante si spegne subito
  /// (con la clessidra) e si riaccende sempre alla fine, anche con un errore, un avviso chiuso o
  /// la rete che cade
  Future<void> _unTocco(Future<void> Function() azione) async {
    if (_impegnato) return;
    setState(() => _occupato = true);
    try {
      await azione();
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _attesa = false);
      await _gestisciErrore(e);
    } catch (e) {
      debugPrint('❌ Azione non riuscita: $e');
      if (mounted) {
        setState(() {
          _attesa = false;
          _errore = _t.t('errore_rete');
        });
      }
    } finally {
      _occupato = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _avanti() async {
    FocusScope.of(context).unfocus();
    // Nota 739 V2: il passo controllato all'inizio e' quello che si salva e si lascia
    final passo = _passo;
    // Nota 461 V3: servizio con il punto ma senza punto scelto: si apre la lista invece dell'errore
    if (passo == 3 && _servizio != null && _ruoloPuntoMancante() != null) {
      await _apriPuntoMancante();
      if (!mounted || _ruoloPuntoMancante() != null) return;
    }
    if (!await _passoValido() || _passo != passo) return;
    // Nota 617 V3 (staff): senza una card toccata vale quella «Scelta» del box (la piu' economica):
    // la si porta nel riepilogo, cosi' Salva la tiene nella bozza e Genera usa quella
    if (Api.staff && passo == 3 && _fornitorePreventivo == null) {
      final predefinita = _cardPredefinita();
      if (predefinita != null) _scegliFornitoreNuova(predefinita);
    }
    setState(() => _attesa = true);
    // Salvataggio con questo passo: il servizio e il prezzo dipendono dai dati gia' scritti
    final ok = await _salvaBozza();
    if (!mounted) return;
    if (!ok) {
      setState(() => _attesa = false);
      return;
    }
    if (passo == 0 || passo == 1) await _salvaInRubricaSeServe(passo == 0 ? _mitt : _dest);
    if (passo == 2) {
      // Nota 461 V3: la tariffa si ricalcola sempre. Se tratta e colli sono quelli di prima e il
      // servizio c'e' ancora, servizio e punti restano; se no si tolgono e, se c'era un punto,
      // un messaggio spiega perche' (mai in silenzio)
      final servizioPrima = _servizio?['id'];
      final mittPrima = _puntoMittente;
      final destPrima = _puntoDestinazione;
      final stessiDati = _chiavePunti == _chiaveDatiPunti();
      _servizio = null;
      _puntoMittente = null;
      _puntoDestinazione = null;
      await _calcola();
      final ancora = (_servizi ?? []).where((s) => s['id'] == servizioPrima).firstOrNull;
      if (stessiDati && ancora != null) {
        _servizio = ancora;
        _puntoMittente = mittPrima;
        _puntoDestinazione = destPrima;
      } else {
        // Nota 530: dal preventivo il servizio resta (col prezzo ricalcolato) finche' c'e'
        if (_rapido && ancora != null) _servizio = ancora;
        if ((mittPrima != null || destPrima != null) && mounted) await _avvisoRubrica(_t.t('punto_non_valido'));
      }
      // Nota 530: _calcola() ha gia' scelto il servizio del preventivo (la prima volta)
      if (_rapido) {
        if (_servizio == null) {
          // non c'e' piu' con questi dati: si sceglie un altro servizio, con l'avviso
          _rapido = false;
          if (mounted && (_servizi ?? []).isNotEmpty) await _avvisoRubrica(_t.t('servizio_preventivo_non_disponibile'));
        } else {
          // dritti al riepilogo: la bozza col servizio (prezzo del riepilogo) e il pagamento
          final salvata = await _salvaBozza();
          if (salvata && !Api.staff) await _caricaPagamento();
          if (!mounted) return;
          setState(() {
            _attesa = false;
            if (salvata && _errore == null) {
              _passo = _passi - 1;
              _mancanti = {};
            }
          });
          return;
        }
      }
    }
    // Nota 510 V10: lo staff non paga per il cliente: niente passo del pagamento
    if (passo == 4 && !Api.staff) await _caricaPagamento();
    if (!mounted) return;
    setState(() {
      _attesa = false;
      if (_errore == null && _passo == passo) {
        _passo = passo + 1;
        _mancanti = {};
        // nota 373 V17: destinatario gia' compilato (rubrica, preventivo, bozza) -> mancanti subito in rosso
        if (_passo == 1 && _compilata(_dest)) _mancanti = _controllaSezione('dest', _dest);
      }
    });
    // Nota 510 V26: lo staff vede le card dei fornitori nel passo 4
    if (_passo == 3) _caricaFornitoriNuova();
  }

  Future<void> _salvaInRubricaSeServe(_Sezione s) async {
    // Nota 434 V21: contatto preso dalla rubrica e completato: si aggiorna lo stesso contatto
    if (s.idRubrica != null) {
      final cambiati = s.cambiati;
      if (!s.aggiornaContatto || cambiati.isEmpty) return;
      try {
        await Api.aggiornaContatto(s.idRubrica!, cambiati);
        s.valoriRubrica = s.perScheda;
        s.aggiornaContatto = false;
        _rubrica = null;
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_t.t('contatto_aggiornato'), textAlign: TextAlign.center)));
        }
      } on ErroreApi catch (e) {
        if (mounted) await _avvisoRubrica(e.messaggio ?? _t.t('rubrica_non_salvata'));
      }
      return;
    }
    if (!s.salvaInRubrica || s.codiceRubrica != null) return;
    try {
      await Api.salvaInRubrica({
        'societa': s.societa.text.trim(),
        'contatto': s.contatto.text.trim(),
        'indirizzo': s.indirizzo.text.trim(),
        'citta': s.citta.text.trim(),
        'cap': s.cap.text.trim(),
        'provincia': s.provincia.text.trim().toUpperCase(),
        'nazione': '${s.nazione?['nome'] ?? ''}',
        'codice_nazione': '${s.nazione?['codice'] ?? ''}',
        'telefono': s.telefono.text.trim(),
        'email': s.email.text.trim().toLowerCase(),
      });
      s.salvaInRubrica = false;
      _rubrica = null; // la prossima apertura la ricarica
    } on ErroreApi catch (e) {
      // la spedizione va avanti lo stesso: si avvisa e basta. Nota 434 V21: col pop-up, come nel
      // gestionale («Questo contatto e' gia' nella tua rubrica»)
      if (mounted) await _avvisoRubrica(e.messaggio ?? _t.t('rubrica_non_salvata'));
    }
  }

  /// Nota 486 V13: cellulari di 9 cifre gia' segnalati (sezione|numero)
  final Set<String> _cellulariAvvertiti = {};

  /// Nota 488: «No, correggo» delle 9 cifre: si torna alla sezione col cursore nel telefono
  void _correggiTelefono(String sezione) {
    setState(() => _passo = sezione == 'mitt' ? 0 : 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (sezione == 'mitt' ? _mitt : _dest).focusTelefono.requestFocus();
    });
  }

  /// Nota 486 V10: telefoni che per il servizio scelto devono essere cellulari e non lo sono (regola del gestionale)
  Future<List<Map<String, dynamic>>> _cellulariMancanti() async => unisciCellulari(
      await Api.cellulariMancanti(
        servizioId: _servizio?['id'],
        mittTelefono: _mitt.telefono.text.trim(),
        mittNazione: '${_mitt.nazione?['codice'] ?? 'IT'}',
        destTelefono: _dest.telefono.text.trim(),
        destNazione: '${_dest.nazione?['codice'] ?? 'IT'}',
        lingua: _t.lingua,
      ),
      // Nota 617 V3: il destinatario si controlla per qualunque servizio; nota 623: anche il mittente
      [
        ...cellulareSezione(_mitt.telefono.text, '${_mitt.nazione?['codice'] ?? 'IT'}', _t, sezione: 'mitt'),
        ...cellulareDestinatario(_dest.telefono.text, '${_dest.nazione?['codice'] ?? 'IT'}', _t),
      ]);

  Future<void> _avvisoRubrica(String testo) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          content: Text(testo, textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('ok')))],
        ),
      );

  Future<void> _calcola() async {
    try {
      final servizi = await Api.calcola({
        'mitt_codice_nazione': _mitt.nazione?['codice'],
        'dest_codice_nazione': _dest.nazione?['codice'],
        'mitt_citta': _mitt.citta.text.trim(),
        'dest_citta': _dest.citta.text.trim(),
        'mitt_cap': _mitt.cap.text.trim(),
        'dest_cap': _dest.cap.text.trim(),
        'residenziale': _residenziale,
        'assicurazione': _assicurazionePerServer, // nota 434 V6
        'colli': _colliPerServer,
      });
      // Nota 461 V3: prima i servizi a domicilio, poi quelli con il punto (nei due gruppi
      // resta l'ordine del server, dal piu' economico)
      final ordinati = [
        ...servizi.where((s) => !_serviziPoint.contains(s['id'])),
        ...servizi.where((s) => _serviziPoint.contains(s['id'])),
      ];
      _servizi = ordinati;
      if (servizi.isEmpty) _errore = _t.t('errore_nessuna_tariffa');
      if (_servizioVoluto != null) {
        _servizio = servizi.where((x) => x['id'] == _servizioVoluto).firstOrNull ?? _servizio;
        _servizioVoluto = null;
      }
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    }
  }

  Future<void> _caricaPagamento() async {
    try {
      _pagamento = await Api.opzioniPagamento(_bozzaId!);
      final p = _pagamento!;
      if (p['prepagato'] == true) {
        _metodo = p['sufficiente'] == true ? 'credito' : null;
      } else if (p['rimessa'] == true) {
        _metodo = null;
      } else {
        _metodo = null;
      }
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    }
  }

  /// Servizi in cui il cliente porta il pacco al punto di partenza: il ritiro non c'e'
  bool get _portaAlPunto => {14, 810}.contains(_servizio?['id']);

  /// Nota 510 V10: per lo staff mai (la spedizione resta da pagare; la richiesta al cliente si
  /// manda dal dettaglio, con «Richiedi pagamento»)
  bool get _servePagamento =>
      !Api.staff && (_pagamento?['prepagato'] == true || _pagamento?['rimessa'] == true);

  // ------------------------------------------------------------------ invio

  /// Un passo indietro. Nota 530: dal riepilogo del percorso rapido si torna ai servizi (per
  /// cambiarlo), e da li' si prosegue come sempre (servizi, ritiro, riepilogo)
  void _indietro() => setState(() {
        if (_rapido && _passo == _passi - 1) {
          _rapido = false;
          _passo = 3;
          // Nota 530 V2: si cambia servizio, il fornitore del preventivo non vale piu'
          _fornitorePreventivo = null;
          _ricaricoFornitore = 0;
        } else {
          _passo--;
        }
        _errore = null;
        _mancanti = {};
        // Nota 510 V26: tornando ai servizi lo staff rivede le card dei fornitori
        if (_passo == 3) WidgetsBinding.instance.addPostFrameCallback((_) => _caricaFornitoriNuova());
      });

  /// Nota 530: nel riepilogo rapido il punto si sceglie (o si cambia) li': poi la bozza si salva
  /// di nuovo, perche' il punto puo' cambiare il prezzo («€ 0,21 in più»)
  Future<void> _puntoDalRiepilogo(String ruolo) async {
    await _scegliPunto(ruolo);
    if (!mounted) return;
    setState(() => _attesa = true);
    await _salvaBozza();
    if (mounted) setState(() => _attesa = false);
  }

  /// Nota 617 V3: «Salva» del riepilogo dello staff: la spedizione non si genera (resta il fornitore
  /// scelto, se c'e') e compare fra le incomplete, da dove si riapre e si completa.
  Future<void> _salvaInBozzaStaff() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    final ok = await _salvaBozza();
    // Nota 656: fatta dall'ufficio, va fra le Incomplete anche nel gestionale (stessa MOS). Se il
    // passaggio non riesce resta la bozza dell'app, che si riapre come prima
    if (ok && _bozzaId != null) {
      try {
        await Api.incompletaDaBozzaStaff(_bozzaId!);
      } on ErroreApi catch (_) {}
    }
    if (!mounted) return;
    setState(() => _attesa = false);
    if (!ok) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        icon: const Icon(Icons.check_circle_outline, color: Stile.verde, size: 40),
        content: Text(TestiAdmin.t('bozza_salvata').replaceAll('{n}', _mos ?? '${_bozzaId ?? ''}'), textAlign: TextAlign.center),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('ok')))],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _invia() async {
    final t = _t;
    // Nota 632: dal riepilogo (anche di una bozza riaperta) ogni sezione deve essere completa.
    // Nota 739 V2: anche per il cliente (spedizione nuova, bozza ripresa, preventivo, percorso
    // rapido): se manca qualcosa si apre la pagina giusta coi campi in rosso
    if (!_sezioniComplete()) return;
    // Nota 617 V3: anche prima di inviare o generare (percorso rapido dal preventivo e bozze
    // riaperte non passano dal destinatario)
    if (!await _cellulariOk()) return;
    // Nota 530: percorso rapido dal preventivo: punto e ritiro si scelgono nel riepilogo, quindi
    // qui i controlli dei passi saltati e la bozza salvata con le scelte
    if (_rapido) {
      if (_ruoloPuntoMancante() != null) {
        await _apriPuntoMancante();
        if (!mounted) return;
        if (_ruoloPuntoMancante() != null) {
          setState(() => _errore = t.t('scegli_punto'));
          return;
        }
      }
      final ritiro = _controllaRitiro();
      if (ritiro != null) {
        setState(() => _errore = ritiro);
        return;
      }
      final totalePrima = _prezzo?['totale'];
      setState(() {
        _attesa = true;
        _errore = null;
      });
      final ok = await _salvaBozza();
      if (!mounted) return;
      setState(() => _attesa = false);
      if (!ok) return;
      // il prezzo e' cambiato (punto o ritiro): si mostra il nuovo prima di inviare
      if (totalePrima != null && _prezzo?['totale'] != totalePrima) {
        setState(() => _errore = t.t('prezzo_ricalcolato'));
        return;
      }
    }
    if (_servePagamento && _metodo == null) {
      setState(() => _errore = t.t('scegli_pagamento'));
      return;
    }
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final costi = Api.staff ? _costiCardScelta() : null;
      final r = await Api.inviaSpedizione(_bozzaId!, _servePagamento ? _metodo : null,
          ricaricoFornitore: _ricaricoAttivo, costoPiuEconomico: costi?.$1, costoFornitore: costi?.$2);
      if (!mounted) return;
      final numero = '${r['nuova_id'] ?? _mos ?? ''}';
      // nota 434 V26: avviso UPS (come sul sito) e ritiro doppio o rifiutato
      await _ritiroDopoInvio(r);
      if (!mounted) return;
      final pagamento = (r['pagamento'] as Map?)?.cast<String, dynamic>();
      if (pagamento?['metodo'] == 'carta' && pagamento?['url'] != null) {
        await _pagaConCarta(numero, '${pagamento!['url']}');
        return;
      }
      if (pagamento?['metodo'] == 'bonifico') {
        await _mostraBonifico(numero, pagamento!);
        return;
      }
      // Nota 510 V29: l'admin (e l'operatore con «Genera» e il permesso) genera subito,
      // senza lasciare una richiesta a se' stesso
      if (Api.staff && HomeStaff.generaSubito) {
        await _generaDopoInvio(numero, int.tryParse('${r['nuova_id'] ?? ''}') ?? _bozzaId!);
        return;
      }
      await _esito(t.t('spedizione_inviata').replaceAll('{n}', numero), riuscito: true);
    } on ErroreApi catch (e) {
      if (e.corpo?['prezzo_aggiornato'] == true) {
        // il listino e' cambiato: si rilegge il prezzo e si chiede di rivedere il riepilogo
        await _salvaBozza();
      }
      if (e.corpo?['data_non_valida'] == true || e.corpo?['ritiro_incompleto'] == true) {
        await _dataNonPiuValida(ritiro: e.corpo?['ritiro_incompleto'] == true);
      }
      // Nota 739 V2: il server ha rifiutato la richiesta coi colli incompleti (nota 739 punto 1):
      // si torna alla pagina dei colli, col messaggio del server che dice cosa manca
      if (e.corpo?['colli_incompleti'] == true && mounted) {
        setState(() {
          _passo = 2;
          _dalRiepilogo = Api.staff; // il cliente prosegue con «Avanti», lo staff torna al riepilogo
          _controllaPasso(); // i campi mancanti che l'app riconosce, in rosso
        });
      }
      await _gestisciErrore(e);
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Nota 510 V29: dopo l'invio dello staff la spedizione si genera subito, con lo stesso codice
  /// della conferma del gestionale (e della schermata Fornitori): si rileggono le card salvate
  /// della spedizione, si prende quella scelta (stesso corriere e codice servizio) e si chiama
  /// Api.confermaFornitore (set-fornitore + genera-spedizione-fornitore, con il controllo della
  /// vendita e dei pagamenti del server). Con la dogana (merce fuori UE) non si genera: resta da
  /// completare al computer. Se qualcosa non va la spedizione resta una richiesta, come prima.
  Future<void> _generaDopoInvio(String numero, int id) async {
    String testo(String chiave, [String motivo = '']) =>
        TestiAdmin.t(chiave).replaceAll('{n}', numero).replaceAll('{motivo}', motivo);
    if (_fuoriUe) {
      await _esito(testo('genera_serve_dogana'), riuscito: false);
      return;
    }
    final scelta = _fornitorePreventivo;
    final servizioId = '${_servizio?['id'] ?? ''}';
    if (scelta == null || servizioId.isEmpty) {
      await _esito(testo('genera_senza_fornitore'), riuscito: false);
      return;
    }
    setState(() => _attesa = true);
    try {
      // Le card fornitori della spedizione nuova le calcola il server in un thread subito dopo
      // l'invio (avvia_precalcolo_fornitori): si aspetta che compaia quella scelta, fino a 45 s
      Map<String, dynamic>? card;
      for (var giro = 0; giro < 15 && card == null; giro++) {
        if (giro > 0) await Future.delayed(const Duration(seconds: 3));
        final r = await Api.quotazioniFornitori(id);
        card = (((r['tariffe_per_servizio'] as Map?)?[servizioId] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .where((c) => c['corriere'] == scelta['corriere'] && c['fornitore_service_code'] == scelta['fornitore_service_code'])
            .firstOrNull;
      }
      if (card == null) {
        if (mounted) setState(() => _attesa = false);
        await _esito(testo('genera_card_assente'), riuscito: false);
        return;
      }
      final esito = await Api.confermaFornitore(id, servizioId, card);
      if (mounted) setState(() => _attesa = false);
      await _esito(testo('genera_fatta').replaceAll('{awb}', '${esito['tracking_number'] ?? ''}'), riuscito: true);
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _attesa = false);
      await _esito(testo('genera_non_riuscita', e.messaggio ?? TestiAdmin.t('errore_caricamento')), riuscito: false);
    }
  }

  /// Nota 436 V2/V3: il server ha rifiutato la data della spedizione (dalle 11 si parte dal giorno
  /// lavorativo dopo) o il ritiro. Si rilegge il primo giorno utile: la data della spedizione si
  /// aggiorna da sola; se il problema e' il ritiro si torna al giorno del ritiro, evidenziato.
  Future<void> _dataNonPiuValida({bool ritiro = false}) async {
    try {
      final dati = await Api.datiNuovaSpedizione();
      final prima = '${dati['prima_data_spedizione'] ?? ''}';
      if (prima.length >= 10) _primaData = prima.substring(0, 10);
      _ultimoRitiro = '${dati['ultima_data_ritiro'] ?? ''}';
    } catch (_) {}
    if (!mounted) return;
    final ritiroIndietro = _ritiro == true &&
        (ritiro || (_ritiroData != null && _primaData != null && _ritiroData!.compareTo(_primaData!) < 0));
    if (ritiroIndietro) {
      setState(() {
        if (_ritiroData != null && _primaData != null && _ritiroData!.compareTo(_primaData!) < 0) {
          _ritiroData = _primaData;
        }
        _mancanti = {'ritiro_data'};
        _passo = 4;
      });
    } else {
      await _salvaBozza();
    }
  }

  /// Nota 434 V26: dopo l'invio. Con UPS il ritiro e' a pagamento: lo stesso avviso del sito,
  /// con «Sì» si prenota con la rotta del sito, con «Annulla» resta «Da prenotare».
  /// Se il ritiro non e' partito (doppione o corriere che rifiuta) lo si dice con le parole del server.
  Future<void> _ritiroDopoInvio(Map<String, dynamic> r) async {
    final testi = (r['testi_ritiro'] as Map?)?.cast<String, dynamic>() ?? {};
    var errore = r['ritiro_error'];
    final id = int.tryParse('${r['nuova_id'] ?? ''}');
    if (r['ritiro_ups_da_confermare'] == true && id != null) {
      setState(() => _attesa = false);
      final si = await confermaRitiroUps(context, testo: testi['ritiro_ups'] as String?);
      if (si) {
        if (mounted) setState(() => _attesa = true);
        try {
          await Api.confermaRitiroUps(id);
        } on ErroreApi catch (e) {
          errore = e.messaggio ?? true;
        }
        if (mounted) setState(() => _attesa = false);
      }
    }
    if (errore == null || errore == false || !mounted) return;
    // Nota 434 V50 V35: titolo «Spedizione generata senza ritiro» e numero della spedizione generata
    await avvisoRitiroNonPrenotato(context,
        titolo: testi['ritiro_ko'] as String?,
        motivo: errore is String ? errore : null,
        numero: '${r['nuova_id'] ?? _mos ?? ''}');
  }

  Future<void> _pagaConCarta(String numero, String url) async {
    final t = _t;
    var esito = await SchermataPagamentoCarta.apri(context, url);
    while (esito != EsitoCarta.riuscito) {
      if (!mounted) return;
      // Non pagata: la spedizione resta in attesa di pagamento. Si riprova o si torna alla bozza
      final scelta = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          title: Text(t.t(esito == EsitoCarta.nonRiuscito ? 'pagamento_non_riuscito' : 'pagamento_non_completato'),
              textAlign: TextAlign.center),
          content: Text(t.t('pagamento_riprova_testo'), textAlign: TextAlign.center),
          actions: [
            Row(children: [
              Expanded(child: _pulsanteBordo(t.t('torna_alla_bozza'), () => Navigator.pop(c, false))),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(t.t('riprova')))),
            ]),
          ],
        ),
      );
      if (!mounted) return;
      if (scelta != true) {
        try {
          await Api.annullaPagamento(int.parse(numero));
        } on ErroreApi catch (e) {
          await _gestisciErrore(e);
          return;
        }
        if (!mounted) return;
        await _esito(t.t('pagamento_annullato_bozza'), riuscito: false);
        return;
      }
      esito = await SchermataPagamentoCarta.apri(context, url);
    }
    if (!mounted) return;
    await _esito(t.t('pagamento_riuscito').replaceAll('{n}', numero), riuscito: true);
  }

  Future<void> _mostraBonifico(String numero, Map<String, dynamic> p) async {
    await RiquadroBonifico.mostra(context, p, titolo: _t.t('spedizione_inviata').replaceAll('{n}', numero));
    // nota 373 V17: dopo l'invio si torna alla home (anche se si era partiti dal preventivo)
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _esito(String testo, {required bool riuscito}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        icon: Icon(riuscito ? Icons.check_circle : Icons.info_outline,
            color: riuscito ? Stile.verde : Stile.grigio, size: 48),
        content: Text(testo, textAlign: TextAlign.center),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('ok')))],
      ),
    );
    // nota 373 V17: dopo l'invio si torna alla home (anche se si era partiti dal preventivo)
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  // ------------------------------------------------------------------ rubrica e punti

  Future<void> _scegliDaRubrica(_Sezione s) async {
    final t = _t;
    if (_rubrica == null) {
      setState(() => _attesa = true);
      try {
        _rubrica = await Api.rubrica();
      } on ErroreApi catch (e) {
        await _gestisciErrore(e);
      }
      if (!mounted) return;
      setState(() => _attesa = false);
      if (_rubrica == null) return;
    }
    final scelto = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colori.fondo,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (_) => SceltaRubrica(voci: _rubrica!, testi: t),
    );
    if (scelto == null) return;
    setState(() {
      s.compila(SchermataNuovaSpedizione.campiDaRubrica(scelto), _nazione('${scelto['codice_nazione_op'] ?? ''}'));
      s.codiceRubrica = scelto['tipo'] == 'contatto' ? '${scelto['codice'] ?? ''}' : null;
      s.salvaInRubrica = false;
      // Nota 434 V21: si ricorda da quale contatto viene, per aggiornarlo invece di duplicarlo
      s.idRubrica = scelto['tipo'] == 'contatto' ? scelto['id'] as int? : null;
      s.valoriRubrica = s.idRubrica == null ? {} : s.perScheda;
      s.aggiornaContatto = false;
      // nota 373 V17: i dati che mancano al contatto si vedono subito in rosso
      _mancanti = _controllaSezione(identical(s, _mitt) ? 'mitt' : 'dest', s);
      _errore = null;
    });
  }

  /// Nota 434 V21: punti dei corrieri del servizio vicino al mittente, ordinati per distanza
  Future<void> _mostraPuntiVicini() async {
    final t = _t;
    setState(() {
      _attesa = true;
      _errore = null;
    });
    List<Map<String, dynamic>> punti = [];
    var nonDeciso = false;
    try {
      final r = await Api.puntiVicini({
        'servizio_id': _servizio?['id'],
        ..._sezionePerServer('mitt', _mitt),
        // Nota 434 V23: il point gia' scelto fissa il corriere
        if ((_puntoDestinazione ?? _puntoMittente)?['rete'] != null) 'rete': (_puntoDestinazione ?? _puntoMittente)!['rete'],
      });
      punti = ((r['punti'] as List?) ?? []).cast<Map<String, dynamic>>();
      nonDeciso = r['corriere_non_deciso'] == true;
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    }
    if (!mounted) return;
    setState(() => _attesa = false);
    if (punti.isEmpty) {
      // Nota 434 V22: servizio con piu' corrieri, il corriere si sceglie alla generazione
      if (_errore == null) setState(() => _errore = t.t(nonDeciso ? 'corriere_non_deciso' : 'nessun_punto'));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colori.fondo,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (_) => _SceltaPunto(
          punti: punti, testi: t, euro: _euro, titolo: t.t('punti_vicini'), nota: t.t('punti_vicini_nota'), soloVedere: true),
    );
  }

  Future<void> _scegliPunto(String ruolo) async {
    final t = _t;
    setState(() {
      _attesa = true;
      _errore = null;
    });
    List<Map<String, dynamic>> punti = [];
    try {
      punti = await Api.puntiServizio({
        'servizio_id': _servizio!['id'],
        'ruolo': ruolo,
        ..._sezionePerServer('mitt', _mitt),
        ..._sezionePerServer('dest', _dest),
        'colli': _colliPerServer,
        'residenziale': _residenziale,
        'assicurazione': _assicurazionePerServer, // nota 434 V6
        // Nota 434 V21: dal server gia' ordinati per distanza, con i km
        'ordina_distanza': true,
      });
    } on ErroreApi catch (e) {
      await _gestisciErrore(e);
    }
    if (!mounted) return;
    setState(() => _attesa = false);
    if (punti.isEmpty) {
      if (_errore == null) setState(() => _errore = t.t('nessun_punto'));
      return;
    }
    final scelto = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colori.fondo,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (_) => _SceltaPunto(
          punti: punti, testi: t, euro: _euro, titolo: t.t(ruolo == 'mittente' ? 'punto_partenza' : 'punto_arrivo')),
    );
    if (scelto == null) return;
    setState(() {
      if (ruolo == 'mittente') {
        _puntoMittente = scelto;
      } else {
        _puntoDestinazione = scelto;
      }
      _chiavePunti = _chiaveDatiPunti();
    });
    _fornitoreDellaRete(scelto);
  }

  /// Nota 623 (staff): un punto di un'altra rete (es. Punto Poste SpedirePro) fa passare alla card
  /// del fornitore di quella rete (la piu' economica), cosi' punto e fornitore vanno d'accordo e la
  /// generazione non si ferma; il prezzo segue la regola 621 V2 della card.
  void _fornitoreDellaRete(Map<String, dynamic> punto) {
    if (!Api.staff) return;
    final ammessi = ((punto['fornitori_rete'] as List?) ?? const []).whereType<Map>().toList();
    final id = '${_servizio?['id'] ?? ''}';
    final card = (((_fornitoriNuova ?? const {})[id] as List?) ?? const []).whereType<Map<String, dynamic>>().toList();
    if (ammessi.isEmpty || card.isEmpty) return;
    bool dellaRete(Map<String, dynamic> c) =>
        ammessi.any((f) => '${f['codice']}'.isNotEmpty && '${f['codice']}' == '${c['fornitore_service_code']}');
    final attuale = _fornitorePreventivo ?? _cardPredefinita();
    if (attuale != null && dellaRete(attuale)) return;
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    final adatte = card.where(dellaRete).toList()..sort((a, b) => n(a['prezzo']).compareTo(n(b['prezzo'])));
    if (adatte.isEmpty) return;
    _scegliFornitoreNuova(adatte.first);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(TestiAdmin.t('fornitore_rete_punto')
            .replaceAll('{f}', '${adatte.first['corriere'] ?? adatte.first['vettore'] ?? ''}'))));
  }

  /// Nota 461 V3: tratta e colli su cui e' stato scelto il punto (se cambiano, il punto va rivisto)
  String? _chiavePunti;
  String _chiaveDatiPunti() => [
        _mitt.nazione?['codice'], _mitt.citta.text.trim(), _mitt.cap.text.trim(),
        _dest.nazione?['codice'], _dest.citta.text.trim(), _dest.cap.text.trim(),
        jsonEncode(_colliPerServer),
      ].join('|');

  /// Nota 461 V3: il ruolo del punto che il servizio scelto vuole e non c'e' ancora (null se nessuno)
  String? _ruoloPuntoMancante() {
    final id = _servizio?['id'];
    if ((id == 14 || id == 810) && _puntoMittente == null) return 'mittente';
    if ({14, 811, 812, 813, 814}.contains(id) && _puntoDestinazione == null) return 'destinazione';
    return null;
  }

  /// Nota 461 V3: apre la lista dei punti che mancano (con Point to Point prima la partenza, poi
  /// l'arrivo); se il cliente chiude senza scegliere ci si ferma
  Future<void> _apriPuntoMancante() async {
    final ruolo = _ruoloPuntoMancante();
    if (ruolo == null) return;
    await _scegliPunto(ruolo);
    if (!mounted) return;
    final scelto = ruolo == 'mittente' ? _puntoMittente : _puntoDestinazione;
    if (scelto != null && _ruoloPuntoMancante() != null) await _apriPuntoMancante();
  }

  // ------------------------------------------------------------------ interfaccia

  InputDecoration _decorazione(String etichetta, String campo) => InputDecoration(
        labelText: etichetta,
        isDense: true,
        enabledBorder: _mancanti.contains(campo)
            ? const OutlineInputBorder(borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.rosso, width: 2))
            : null,
      );

  /// Nota 510 V19: scelta da Citta' o CAP: citta', CAP e provincia (come i campi del gestionale)
  void _localitaScelta(String pre, _Sezione s, Map<String, dynamic> d, {required bool daCitta}) {
    setState(() {
      s.codiceRubrica = null;
      _mancanti = {};
    });
    _accordi[pre]!.scelta(d, daCitta: daCitta);
  }

  /// Nota 550 V2: CAP e citta' d'accordo anche qui, per mittente e destinatario
  late final Map<String, AccordoCapCitta> _accordi = {
    for (final (pre, s) in [('mitt', _mitt), ('dest', _dest)])
      pre: AccordoCapCitta(
          cap: s.cap,
          citta: s.citta,
          provincia: s.provincia,
          nazione: () => '${s.nazione?['codice'] ?? ''}',
          testoNonTrovato: () => Testi.di(context).t('cap_non_trovato'), // nota 725 V5
          sbagliati: (messaggio, campo) => setState(() {
                _mancanti = {'${pre}_$campo'};
                _errore = messaggio;
              })),
  };

  Widget _campo(TextEditingController c, String etichetta, String campo,
          {TextInputType? tipo,
          int? max,
          _Sezione? sezione,
          TextCapitalization maiuscole = TextCapitalization.none,
          FocusNode? focus,
          int righe = 1}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          focusNode: focus,
          // Nota 623: un indirizzo (o una societa') lungo va a capo e si legge intero
          minLines: 1,
          maxLines: righe,
          keyboardType: tipo ?? (righe > 1 ? TextInputType.text : null),
          maxLength: max,
          textCapitalization: maiuscole,
          textInputAction: TextInputAction.next,
          onChanged: (_) {
            // dato ritoccato: non e' piu' quello della rubrica
            if (sezione != null && sezione.codiceRubrica != null) setState(() => sezione.codiceRubrica = null);
            if (_mancanti.isNotEmpty || _errore != null) {
              setState(() {
                _mancanti = {};
                _errore = null;
              });
            }
          },
          decoration: _decorazione(etichetta, campo).copyWith(counterText: ''),
        ),
      );

  /// Nota 434 V50 V35: bordo e scritta verdi (Indietro e simili)
  Widget _pulsanteBordo(String testo, VoidCallback? azione, {IconData? icona}) =>
      ServizioPulsanteBordo(testo: testo, onPressed: azione, icona: icona);

  /// Nota 434 V6: cosa costa l'assicurazione (percentuale del valore, con un minimo)
  String? _testoAssicurazione(Testi t) {
    final a = (_dati['assicurazione'] as Map?) ?? {};
    final perc = (a['percentuale'] as num?) ?? num.tryParse('${a['percentuale'] ?? ''}');
    final minimo = (a['minimo'] as num?) ?? num.tryParse('${a['minimo'] ?? ''}');
    if (perc == null || perc <= 0) return null;
    return t.t('assicurazione_costo')
        .replaceAll('{percentuale}', '% ${_numeroLingua(perc, decimali: perc == perc.roundToDouble() ? 0 : 2)}')
        .replaceAll('{minimo}', '€ ${_numeroLingua(minimo ?? 0, decimali: 2)}');
  }

  /// Nota 434 V6: destinazione fuori UE (la merce si spedisce dal sito, i documenti da qui)
  bool get _destFuoriUe =>
      _dest.nazione != null && Api.fuoriUe('${_dest.nazione?['codice'] ?? ''}', _dest.cap.text, _ue, _territori);

  Widget _sezione(String pre, _Sezione s) {
    final t = _t;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Nota 434 V6: detto subito, non al passo dei colli
      if (pre == 'dest' && _destFuoriUe)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(t.t('fuori_ue_avviso'),
              textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso, fontSize: 13)),
        ),
      _campo(s.societa, t.t('societa'), '${pre}_societa', sezione: s, maiuscole: TextCapitalization.words, righe: 3),
      _campo(s.contatto, t.t('nome'), '${pre}_contatto', sezione: s, maiuscole: TextCapitalization.words, righe: 2),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          onTap: () async {
            final n = await SceltaNazione.apri(context, _nazioni);
            if (n == null) return;
            setState(() {
              s.nazione = n;
              s.codiceRubrica = null;
              _mancanti.remove('${pre}_nazione');
            });
          },
          child: InputDecorator(
            decoration: _decorazione(t.t('nazione'), '${pre}_nazione').copyWith(suffixIcon: const Icon(Icons.arrow_drop_down)),
            // nota 434 V50 V36: testo grande come negli altri campi
            child: Text(s.nazione == null ? '' : '${s.nazione!['nome']} (${s.nazione!['codice']})',
                style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
      ),
      // Nota 434 V22: ordine Nazione, Indirizzo, Citta', CAP e Provincia; nell'indirizzo i suggerimenti
      // di Google cercano solo nella nazione scelta
      IndirizzoGoogle(
        controller: s.indirizzo,
        codiceNazione: '${s.nazione?['codice'] ?? ''}',
        citta: s.citta,
        campo: (controller, focus) => _campo(controller, t.t('indirizzo'), '${pre}_indirizzo',
            sezione: s, max: 35, maiuscole: TextCapitalization.words, focus: focus, righe: 3),
        scelto: (d) => setState(() {
          String v(String k) => '${d[k] ?? ''}'.trim();
          if (v('indirizzo').isNotEmpty) s.indirizzo.text = v('indirizzo');
          if (v('citta').isNotEmpty) s.citta.text = v('citta');
          if (v('cap').isNotEmpty) s.cap.text = v('cap');
          final prov = v('provincia');
          s.provincia.text = prov.length > 3 ? '' : prov.toUpperCase();
          s.codiceRubrica = null;
          _mancanti = {};
        }),
      ),
      // Nota 510 V19: Citta' e CAP coi suggerimenti di Google (zone postali e localita' della nazione
      // scelta), come i campi del gestionale: scegliendo si scrivono citta', CAP e provincia
      IndirizzoGoogle(
        controller: s.citta,
        codiceNazione: '${s.nazione?['codice'] ?? ''}',
        localita: true,
        cap: _accordi[pre]!.capFiltro, // nota 550 V2: dopo il CAP solo le citta' di quel CAP
        campo: (controller, focus) =>
            _campo(controller, t.t('citta'), '${pre}_citta', sezione: s, maiuscole: TextCapitalization.words, focus: focus),
        scelto: (d) => _localitaScelta(pre, s, d, daCitta: true),
      ),
      // Nota 434 V21: CAP (fino a 10 caratteri) e provincia sulla stessa riga
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Nota 373 V18: CAP come nel gestionale (obbligatorio con formato, o niente se la nazione non lo ha)
        if (CampoCap.serve(s.nazione)) ...[
          Expanded(
            child: IndirizzoGoogle(
              controller: s.cap,
              codiceNazione: '${s.nazione?['codice'] ?? ''}',
              localita: true,
              scelto: (d) => _localitaScelta(pre, s, d, daCitta: false),
              campo: (controller, focus) => AvvisoCap(avviso: _accordi[pre]!.avviso, child: CampoCap(
                controller: controller,
                focus: focus,
                nazione: s.nazione,
                decorazione: _decorazione(t.t('cap'), '${pre}_cap'),
                cambiato: () {
                  if (s.codiceRubrica != null || _mancanti.isNotEmpty) {
                    setState(() {
                      s.codiceRubrica = null;
                      _mancanti.remove('${pre}_cap');
                      if (_mancanti.isEmpty) _errore = null; // nota 725 V2: corretto il CAP, via il messaggio
                    });
                  }
                  _accordi[pre]!.capScritto();
                },
              )),
            ),
          ),
          const SizedBox(width: 8),
        ] else
          const Spacer(),
        SizedBox(
            width: 96,
            child: _campo(s.provincia, t.t('prov'), '${pre}_provincia',
                sezione: s, max: s.italia ? 2 : 3, maiuscole: TextCapitalization.characters)),
      ]),
      AvvisoCapScritta(avviso: _accordi[pre]!.avviso), // nota 725 V3
      _campo(s.telefono, t.t('telefono'), '${pre}_telefono',
          sezione: s, tipo: TextInputType.phone, max: 15, focus: s.focusTelefono),
      _campo(s.email, t.t('email_campo'), '${pre}_email', sezione: s, tipo: TextInputType.emailAddress, max: 50),
      // Nota 434 V21: un contatto preso dalla rubrica non si salva doppio; se e' stato completato
      // o corretto si puo' aggiornare
      if (s.idRubrica != null && s.cambiati.isNotEmpty)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: Stile.verde,
          value: s.aggiornaContatto,
          title: Text(t.t('aggiorna_contatto')),
          onChanged: (v) => setState(() => s.aggiornaContatto = v ?? false),
        )
      else if (s.codiceRubrica == null && s.idRubrica == null)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: Stile.verde,
          value: s.salvaInRubrica,
          title: Text(t.t('salva_in_rubrica')),
          onChanged: (v) => setState(() => s.salvaInRubrica = v ?? false),
        ),
      // Nota 373 V23: solo la scritta, in basso a destra nel mittente
      if (pre == 'mitt')
        PulisciCampi(
          pulisci: () => setState(() {
            for (final c in s.campi) {
              c.clear();
            }
            s.dimenticaRubrica();
            _mancanti = {};
          }),
        ),
    ]);
  }

  // nota 434 V50 V35: l'unita' sta nell'etichetta, niente «cm» dentro il campo
  Widget _campoNumero(TextEditingController c, String etichetta, String campo) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) {
          if (_mancanti.isNotEmpty) setState(() => _mancanti = {});
        },
        decoration: servizioDecorazioneMisura(_decorazione(etichetta, campo)),
      );

  /// Nota 434 V21: testo del gestionale (envelope_unico)
  Future<void> _avvisoEnvelope() => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          content: Text(_t.t('envelope_unico'), textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('ok')))],
        ),
      );

  Widget _passoColli() {
    final t = _t;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // nota 434 V50 V35: quello scelto verde
      ServizioSceltaDueVoci(
        key: _chiaveTipo,
        sinistra: t.t('documenti'),
        destra: t.t('merce'),
        // Nota 434 V21: finche' il cliente non sceglie, nessuno dei due e' evidenziato
        scelta: _tipoScelto ? _documenti : null,
        errore: _mancanti.contains('tipologia'),
        // Nota 373 V8: cambiando Documenti/Merce si azzerano imballaggio, peso e misure
        onScelta: (documenti) => setState(() {
          _tipoScelto = true;
          _mancanti.remove('tipologia');
          _documenti = documenti;
          // l'avviso di prima (es. dogana per la merce) non vale piu'
          _errore = null;
          for (final c in _colli) {
            c.imballaggio = null;
            for (final campo in [c.peso, c.lunghezza, c.larghezza, c.altezza]) {
              campo.clear();
            }
          }
        }),
      ),
      const SizedBox(height: 24),
      for (var i = 0; i < _colli.length; i++)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: EdgeInsets.zero, // nota 434 V29: niente riquadro intorno al collo
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  child: Text('${t.t('collo')} ${i + 1}',
                      style: TextStyle(color: context.colori.testo, fontWeight: FontWeight.w600, fontSize: 16))),
              // Nota 643: misure con la fotocamera; restano correggibili nelle caselle, il peso si scrive
              PulsanteMisura(
                onMisure: (m) => setState(() {
                  _colli[i].lunghezza.text = '${m.lunghezza}';
                  _colli[i].larghezza.text = '${m.larghezza}';
                  _colli[i].altezza.text = '${m.altezza}';
                }),
              ),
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
                if (_imballaggi.isNotEmpty) ...[
                  // Nota 434 V31: prima Documenti o Merce, poi l'imballaggio
                  CampoBloccato(
                    bloccato: !_tipoScelto,
                    avviso: t.t('prima_documenti_o_merce'),
                    vai: _chiaveTipo,
                    child: DropdownButtonFormField<int>(
                    // la chiave cambia col valore: l'azzeramento da Documenti/Merce si vede subito
                    key: ValueKey('imballaggio_${i}_${_colli[i].imballaggio}'),
                    // un valore non in elenco (es. Envelope con Merce) farebbe cadere la tendina
                    initialValue: _imballaggi.any((im) => im['id'] == _colli[i].imballaggio) ? _colli[i].imballaggio : null,
                    isDense: true,
                    decoration: _decorazione(t.t('imballaggio'), 'imballaggio_$i'),
                    items: [
                      for (final im in _imballaggi)
                        DropdownMenuItem(value: im['id'] as int, child: Text('${im['nome']}')),
                    ],
                    onChanged: (v) {
                      // Nota 434 V21: l'Envelope si spedisce da solo, come nel gestionale
                      if (v == 1 && _colli.length > 1) {
                        _avvisoEnvelope();
                        setState(() {});
                        return;
                      }
                      setState(() {
                        _colli[i].imballaggio = v;
                        _mancanti.remove('imballaggio_$i');
                        _misureImballaggio(_colli[i], v);
                      });
                    },
                  ),
                  ),
                  const SizedBox(height: 12),
                ],
                // nota 434 V50 V35: peso e misure su una sola riga, come nel preventivo
                Row(children: [
                  Expanded(child: _campoNumero(_colli[i].peso, t.t('peso_kg_breve'), 'peso_$i')),
                  const SizedBox(width: 8),
                  Expanded(child: _campoNumero(_colli[i].lunghezza, t.t('lung_cm'), 'lunghezza_$i')),
                  const SizedBox(width: 8),
                  Expanded(child: _campoNumero(_colli[i].larghezza, t.t('larg_cm'), 'larghezza_$i')),
                  const SizedBox(width: 8),
                  Expanded(child: _campoNumero(_colli[i].altezza, t.t('alt_cm'), 'altezza_$i')),
                ]),
              ]),
            ),
          ]),
        ),
      // nota 434 V50 V35: «+ Aggiungi collo» solo scritta verde
      ServizioAggiungiCollo(
        testo: t.t('aggiungi_collo'),
        onPressed: () {
          // Nota 434 V21: con un Envelope non si aggiungono colli
          if (_colli.any((c) => c.imballaggio == 1)) {
            _avvisoEnvelope();
            return;
          }
          final nuovo = _Collo()..imballaggio = _colli.last.imballaggio;
          setState(() => _colli.add(nuovo));
        },
      ),
      const SizedBox(height: 10),
      _campo(_descrizione, t.t('descrizione_contenuto'), 'descrizione', max: 15),
      // Nota 434 V6: assicurazione, come sul sito (percentuale e minimo del cliente)
      if (_documenti)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: Stile.verde,
          value: _coperturaDocumenti,
          title: Text(t.t('copertura_documenti'),
              style: TextStyle(color: context.colori.testo, fontWeight: FontWeight.w600, fontSize: 16)),
          // Nota 435 V2: si paga per qualsiasi destinazione, con le condizioni del cliente
          // (il server manda il costo giusto: minimo del contatto o card standard)
          subtitle: ((_dati['copertura_documenti'] as Map?)?['costo'] as num?) != null
              ? Text(SchermataProfiloState.euro((_dati['copertura_documenti'] as Map)['costo'] as num, t.lingua),
                  style: TextStyle(color: Stile.grigio, fontSize: 12))
              : null,
          onChanged: (v) => setState(() => _coperturaDocumenti = v),
        )
      else ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _assicurazione,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            // Nota 434 V31: alto come gli altri campi; azzurro come il campo Assicurazione del form
            // spedizione dell'admin (#03A9F4); nel tema scuro #4FC3F7, che si legge sul grigio #3D3D3D
            decoration: InputDecoration(
              labelText: t.t('assicurazione'),
              isDense: true,
              prefixText: '€ ',
              labelStyle: TextStyle(color: Stile.azzurroAssicurazione),
              floatingLabelStyle: TextStyle(color: Stile.azzurroAssicurazione),
              enabledBorder: OutlineInputBorder(
                  borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.azzurroAssicurazione, width: 1.5)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.azzurroAssicurazione, width: 2)),
            ),
          ),
        ),
        if ((_testoAssicurazione(t) ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_testoAssicurazione(t)!, style: TextStyle(color: Stile.grigio, fontSize: 12)),
          ),
      ],
      // Nota 453: con la consegna in un centro autorizzato gia' scelta la domanda non serve e si
      // nasconde (resta il valore scelto); tolto il centro ricompare
      if (_puntoDestinazione == null) ...[
      const SizedBox(height: 12),
      Text(t.t('destinatario_e'),
          style: TextStyle(color: _mancanti.contains('residenziale') ? Stile.rosso : Stile.grigio, fontSize: 13)),
      Row(children: [
        for (final (valore, chiave) in [(0, 'azienda'), (1, 'privato')])
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ServizioRadio<int>(
                valore: valore,
                gruppo: _residenziale,
                testo: t.t(chiave),
                onChanged: (v) => setState(() => _residenziale = v),
              ),
            ),
          ),
      ]),
      // Nota 434 V22 (proposta V16)
      Text(t.t('prezzo_azienda_privato'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
      ],
      if (_fuoriUe) ...[
        const SizedBox(height: 16),
        SezioneDogana(
          dati: _dogana,
          motivi: ((_dati['motivi_esportazione'] as List?) ?? []).cast<Map<String, dynamic>>(),
          mancanti: _mancanti,
          cambiato: () => setState(() {}),
        ),
      ],
    ]);
  }

  /// Nota 434 V21: spiegazione dei servizi con point (null per gli altri)
  String? _infoPoint(dynamic id) => switch (id) {
        810 => _t.t('info_point_home'),
        14 => _t.t('info_point_point'),
        811 || 812 || 813 || 814 => _t.t('info_home_point'),
        _ => null,
      };

  /// Nota 461 V3: scritta sotto il nome dei servizi con il punto (null per gli altri)
  Future<void> _spiegaPoint(Map<String, dynamic> s) => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          title: Text('${s['nome'] ?? ''}', textAlign: TextAlign.center),
          content: Text(_infoPoint(s['id']) ?? '', textAlign: TextAlign.center),
          actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(_t.t('ok')))],
        ),
      );

  /// Nota 510 V26: per lo staff il passo 4 ha lo stesso box del preventivo dello staff: nome,
  /// consegna e giorni, prezzo; la freccia apre le card dei fornitori (la scelta va nella bozza,
  /// nota 530 V2). Niente Spedisci nel box: si va avanti col pulsante in fondo alla pagina.
  Widget _passoServizioStaff() {
    final t = _t;
    final servizi = _servizi ?? [];
    final nomi = {
      for (final s in servizi)
        '${s['id']}': {
          'nome': s['nome'],
          'colore': s['colore'],
          'vendita': s['totale'],
          'iva_inclusa': s['iva_inclusa'],
          'consegna': scrittaServizio(s, t.t),
          'picco': scrittaPicco(s, t.t, _euro), // nota 561
          'tempo': s['tempo_consegna'],
        },
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t.t('tocca_tariffa'), style: TextStyle(color: Stile.grigio, fontSize: 14)),
      ),
      if (_fornitoriNuovaErrore != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(_fornitoriNuovaErrore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
        ),
      ElencoServiziFornitori(
        perServizio: _fornitoriNuova ?? const {},
        nomi: nomi,
        tuttiIServizi: true,
        attesa: _fornitoriNuovaAttesa,
        predefinita: true,
        scelta: _fornitorePreventivo,
        apertoIniziale: _servizio == null ? null : '${_servizio!['id']}',
        onScegli: _scegliFornitoreNuova,
        onApri: _scegliServizioNuova,
      ),
      // Nota 623: il point scelto (nome e indirizzo) si vede sotto il servizio e si cambia da qui
      if (_servizio != null && _serviziPoint.contains(_servizio!['id'])) ...[
        const SizedBox(height: 8),
        if (_servizio!['id'] == 14 || _servizio!['id'] == 810)
          _rigaPunto(t.t('punto_partenza'), _puntoMittente, () => _scegliPunto('mittente'), _togliPunti),
        if (_servizio!['id'] != 810)
          _rigaPunto(t.t('punto_arrivo'), _puntoDestinazione, () => _scegliPunto('destinazione'), _togliPunti),
      ],
      // Nota 617 V3: scelto il corriere, subito i suoi punti drop-off vicino al mittente
      _puntiDropStaff(),
    ]);
  }

  /// Nota 617 V3 (staff): punti drop-off del vettore della card scelta, vicino al mittente
  List<Map<String, dynamic>>? _puntiDrop;
  String? _puntiDropChiave;
  bool _puntiDropAttesa = false;

  /// Nota 617 V3: la card «Scelta» del box aperto quando non se ne tocca una: la piu' economica
  /// (lo stesso ordine dell'elenco delle card)
  Map<String, dynamic>? _cardPredefinita() {
    num prezzo(Map m) => m['prezzo'] is num ? m['prezzo'] as num : num.tryParse('${m['prezzo']}') ?? 0;
    return (((_fornitoriNuova ?? const {})['${_servizio?['id']}'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .fold<Map<String, dynamic>?>(null, (a, m) => a == null || prezzo(m) < prezzo(a) ? m : a);
  }

  String? _vettoreScelto() {
    final c = _fornitorePreventivo ?? _cardPredefinita();
    if (c == null) return null;
    final v = '${c['vettore'] ?? c['corriere'] ?? ''}'.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _caricaPuntiDrop() async {
    final vettore = _vettoreScelto();
    final chiave = vettore == null ? null : '$vettore|${_servizio?['id']}|${_mitt.cap.text.trim()}';
    if (chiave == _puntiDropChiave) return;
    _puntiDropChiave = chiave;
    if (vettore == null || _servizio == null) {
      setState(() => _puntiDrop = null);
      return;
    }
    setState(() {
      _puntiDrop = null;
      _puntiDropAttesa = true;
    });
    List<Map<String, dynamic>> punti = [];
    try {
      final r = await Api.puntiVicini({
        'servizio_id': _servizio!['id'],
        ..._sezionePerServer('mitt', _mitt),
        'vettore': vettore,
      });
      punti = ((r['punti'] as List?) ?? []).cast<Map<String, dynamic>>();
    } on ErroreApi catch (_) {
      // solo un aiuto: senza punti resta la scritta
    }
    if (!mounted || chiave != _puntiDropChiave) return;
    setState(() {
      _puntiDrop = punti;
      _puntiDropAttesa = false;
    });
  }

  Widget _puntiDropStaff() {
    final vettore = _vettoreScelto();
    // la card puo' arrivare dal preventivo o da una bozza: i punti si chiedono appena cambia
    final chiave = vettore == null ? null : '$vettore|${_servizio?['id']}|${_mitt.cap.text.trim()}';
    if (Api.staff && chiave != _puntiDropChiave) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _caricaPuntiDrop();
      });
    }
    if (!Api.staff || vettore == null) return const SizedBox.shrink();
    final t = _t;
    final punti = _puntiDrop ?? const <Map<String, dynamic>>[];
    String riga(Map<String, dynamic> p) {
      final km = p['km'] as num?;
      return [
        if (km != null) _SceltaPunto.kmTesto(km, t.lingua),
        '${p['name'] ?? ''}'.trim(),
        '${p['address'] ?? ''}, ${p['zip_code'] ?? ''} ${p['city'] ?? ''}'.trim(),
      ].where((x) => x.isNotEmpty && x != ',').join(' · ');
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(borderRadius: Stile.angoli, border: Border.all(color: Stile.verde.withValues(alpha: .5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.place_outlined, color: Stile.verde, size: 20),
            const SizedBox(width: 8),
            Expanded(
                child: Text(TestiAdmin.t('punti_drop').replaceAll('{v}', vettore),
                    style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 8),
          if (_puntiDropAttesa)
            const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()))
          else if (punti.isEmpty)
            Text(TestiAdmin.t('punti_drop_nessuno'), style: TextStyle(color: Stile.grigio, fontSize: 13))
          else ...[
            for (final p in punti.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(riga(p), style: const TextStyle(fontSize: 13)),
              ),
            if (punti.length > 3)
              TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: context.colori.fondo,
                  shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                  builder: (_) => _SceltaPunto(
                      punti: punti, testi: t, euro: _euro, titolo: t.t('punti_vicini'), nota: t.t('punti_vicini_nota'), soloVedere: true),
                ),
                child: Text(TestiAdmin.t('punti_drop_tutti').replaceAll('{n}', '${punti.length}')),
              ),
          ],
        ]),
      ),
    );
  }

  /// Nota 486 V10: servizio con consegna al punto, prima l'avviso se servono i cellulari (o la
  /// conferma delle 9 cifre, nota 488), poi la lista dei punti. Cliente e staff.
  void _cellulariPoiPunto(Map<String, dynamic> s) {
    _cellulariMancanti().then((voci) async {
      if (!mounted || _servizio?['id'] != s['id']) return;
      final mancanti = cellulariBloccanti(voci);
      final avvertenze = avvertenzeNuove(voci, _cellulariAvvertiti);
      if (mancanti.isNotEmpty) {
        await mostraAvvisoCellulari(context, mancanti, titolo: _t.t('attenzione'), ok: _t.t('ok'));
      } else if (avvertenze.isNotEmpty) {
        final si = await confermaNoveCifre(context, avvertenze, titolo: _t.t('attenzione'));
        if (!mounted) return;
        if (!si) {
          _correggiTelefono('${avvertenze.first['sezione']}');
          return;
        }
        segnaAvvertiti(avvertenze, _cellulariAvvertiti);
      }
      if (mounted && _servizio?['id'] == s['id']) _apriPuntoMancante();
    });
  }

  /// Nota 510 V26: aprire un box sceglie il suo servizio (come il tocco sulla card del cliente)
  void _scegliServizioNuova(String id) {
    final s = (_servizi ?? []).where((x) => '${x['id']}' == id).firstOrNull;
    if (s == null) return;
    final altra = s['id'] != _servizio?['id'];
    final avevaPunto = _puntoMittente != null || _puntoDestinazione != null;
    setState(() {
      _servizio = s;
      if (altra) {
        _puntoMittente = null;
        _puntoDestinazione = null;
        // la card del fornitore di un altro servizio non vale piu'
        if (_servizioDellaCard(_fornitorePreventivo) != id) {
          _fornitorePreventivo = null;
          _ricaricoFornitore = 0;
        }
      }
      _errore = null;
    });
    if (_serviziPoint.contains(s['id'])) {
      _cellulariPoiPunto(s); // nota 486 V10 (nota 617 V2: anche per lo staff)
    } else if (altra && avevaPunto) {
      _avvisoRubrica(_t.t('punto_tolto_servizio')); // nota 510 V27
    }
  }

  /// Nota 510 V26: la card del fornitore toccata (null = tolta): vale anche il suo servizio
  void _scegliFornitoreNuova(Map<String, dynamic>? c) {
    final id = _servizioDellaCard(c);
    setState(() {
      _fornitorePreventivo = c;
      _ricaricoFornitore = c == null || id == null ? 0 : _ricaricoNuova(id, c);
      if (id != null && '${_servizio?['id']}' != id) {
        _servizio = (_servizi ?? []).where((x) => '${x['id']}' == id).firstOrNull ?? _servizio;
      }
      _errore = null;
    });
    _caricaPuntiDrop(); // nota 617 V3
  }

  String? _servizioDellaCard(Map<String, dynamic>? c) {
    if (c == null) return null;
    for (final e in (_fornitoriNuova ?? const <String, dynamic>{}).entries) {
      if (((e.value as List?) ?? const []).any((x) => identical(x, c))) return e.key;
    }
    return null;
  }

  /// Nota 530 V2: differenza lorda fra la card scelta e la piu' economica del servizio
  num _ricaricoNuova(String servizioId, Map<String, dynamic> scelta) {
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    final prezzi = [
      for (final c in ((_fornitoriNuova?[servizioId] as List?) ?? const []).whereType<Map>())
        if (n(c['prezzo']) > 0) n(c['prezzo'])
    ];
    if (prezzi.isEmpty) return 0;
    final minimo = prezzi.reduce((a, b) => a < b ? a : b);
    // Nota 623: regola 621 V2 (stessa percentuale di guadagno del piu' economico) sul totale del
    // box del servizio, lo stesso conto che il server rifa' all'invio con i due costi
    final totale = n((_servizi ?? []).where((s) => '${s['id']}' == servizioId).firstOrNull?['totale']);
    // Nota 623 V2: sui servizi Point resta la differenza di costo (uguale a quella accanto al punto)
    return ElencoServiziFornitori.ricaricoPer(servizioId, totale, minimo, n(scelta['prezzo']));
  }

  /// Nota 623: costo della card piu' economica del servizio e della card scelta, per l'invio
  /// (il server rifa' il ricarico con la regola 621 V2: costo_piu_economico, costo_fornitore)
  (num, num)? _costiPreventivo;

  (num, num)? _costiCardScelta() {
    final c = _fornitorePreventivo;
    final id = _servizioDellaCard(c) ?? '${_servizio?['id'] ?? ''}';
    if (c == null) return null;
    // card arrivata dal preventivo, senza le card della spedizione caricate
    if (_fornitoriNuova == null) return _costiPreventivo;
    num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
    final prezzi = [
      for (final x in ((_fornitoriNuova?[id] as List?) ?? const []).whereType<Map>())
        if (n(x['prezzo']) > 0) n(x['prezzo'])
    ];
    if (prezzi.isEmpty || n(c['prezzo']) <= 0) return null;
    return (prezzi.reduce((a, b) => a < b ? a : b), n(c['prezzo']));
  }

  /// Nota 510 V26: le card dei fornitori per il passo 4 dello staff, con gli stessi campi del
  /// preventivo dello staff. Si chiedono di nuovo solo se i dati della spedizione sono cambiati.
  Future<void> _caricaFornitoriNuova() async {
    if (!Api.staff || (_servizi ?? []).isEmpty) return;
    final dati = {
      'servizi_ids': [for (final s in _servizi!) s['id']],
      'servizi': [
        for (final s in _servizi!) {'id': s['id'], 'nome': s['nome'], 'tariffa_base': s['tariffa'] ?? s['nolo']}
      ],
      'mitt_cap': _mitt.cap.text.trim(),
      'mitt_citta': _mitt.citta.text.trim(),
      'mitt_codice_nazione': _mitt.nazione?['codice'],
      'dest_cap': _dest.cap.text.trim(),
      'dest_citta': _dest.citta.text.trim(),
      'dest_codice_nazione': _dest.nazione?['codice'],
      'tipo_spedizione': _documenti ? 'DOCS' : 'PKG',
      'residenziale_radio': _residenziale == 1 ? 1 : 0,
      'fatturazione': 1,
      'mitt_codice_cliente': Api.perCliente == SchermataSceltaCliente.codiceOccasionale ? '' : (Api.perCliente ?? ''),
      'colli_form': [
        for (final c in _colliPerServer)
          {
            'peso': c['peso'],
            'lunghezza': c['lunghezza'],
            'larghezza': c['larghezza'],
            'altezza': c['altezza'],
            'imballaggio': c['imballaggio'],
          }
      ],
    };
    final chiave = jsonEncode(dati);
    if (chiave == _chiaveFornitoriNuova && (_fornitoriNuova != null || _fornitoriNuovaAttesa)) return;
    _chiaveFornitoriNuova = chiave;
    final giro = ++_giroFornitoriNuova;
    setState(() {
      _fornitoriNuova = null;
      _fornitoriNuovaErrore = null;
      _fornitoriNuovaAttesa = true;
    });
    try {
      final r = await Api.fornitoriPreventivoStaff(dati);
      if (!mounted || giro != _giroFornitoriNuova) return;
      final per = ((r['tariffe_per_servizio'] as Map?) ?? {}).cast<String, dynamic>();
      setState(() {
        _fornitoriNuova = per;
        // la card arrivata dal preventivo: la stessa fra quelle appena lette (fornitore e servizio)
        final f = _fornitorePreventivo;
        if (f != null && _servizio != null) {
          final uguale = ((per['${_servizio!['id']}'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .where((c) => c['corriere'] == f['corriere'] && c['fornitore_service_code'] == f['fornitore_service_code'])
              .firstOrNull;
          if (uguale != null) _fornitorePreventivo = uguale;
        }
      });
    } on ErroreApi catch (e) {
      if (mounted && giro == _giroFornitoriNuova) {
        setState(() {
          _fornitoriNuovaErrore = e.messaggio ?? TestiAdmin.t('errore_caricamento');
          _chiaveFornitoriNuova = null;
        });
      }
    } finally {
      if (mounted && giro == _giroFornitoriNuova) setState(() => _fornitoriNuovaAttesa = false);
    }
  }

  Widget _passoServizio() {
    if (Api.staff) return _passoServizioStaff();
    final t = _t;
    final servizi = _servizi ?? [];
    final id = _servizio?['id'] as int?;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(t.t('tocca_tariffa'), style: TextStyle(color: Stile.grigio, fontSize: 14)),
      ),
      // Nota 434 V50 V35: le card come le tariffe del preventivo (niente tempi di consegna,
      // decisione V21); restano le «i» dei servizi Point
      for (final s in servizi)
        ServizioCard(
          nome: '${s['nome'] ?? ''}',
          colore: StrisciaServizio.daTesto(s['colore']),
          prezzo: _euro(s['totale'] as num?),
          testoIva: s['iva_inclusa'] == true ? t.t('iva_inclusa') : null,
          areaRemota: scrittaAreaRemota(s, t.t),
          picco: scrittaPicco(s, t.t, _euro),
          scelto: s['id'] == id,
          // Nota 461 V3: un'altra card toglie i punti scelti (anche verso il domicilio); con una
          // card con il punto si apre subito la lista
          onTap: () {
            final altra = s['id'] != id;
            final avevaPunto = _puntoMittente != null || _puntoDestinazione != null;
            setState(() {
              _servizio = s;
              if (altra) {
                _puntoMittente = null;
                _puntoDestinazione = null;
              }
              _errore = null;
            });
            if (_serviziPoint.contains(s['id'])) {
              _cellulariPoiPunto(s); // nota 486 V10
            } else if (altra && avevaPunto) {
              // Nota 510 V27: il punto tolto si dice chiaro, e il messaggio resta finche' non si chiude
              _avvisoRubrica(_t.t('punto_tolto_servizio'));
            }
          },
          onInfo: _infoPoint(s['id']) != null ? () => _spiegaPoint(s) : null,
          // Nota 464 V7: scritta sotto il nome e tempo di consegna, decisi dal server
          sottotitolo: scrittaServizio(s, _t.t),
          tempo: s['tempo_consegna'] as String?,
          testoSpedisci: t.t('spedisci'),
          onSpedisci: _impegnato ? null : () => _unTocco(_avanti),
        ),
      if (id != null && _serviziPoint.contains(id)) ...[
        const SizedBox(height: 8),
        if (id == 14 || id == 810)
          _rigaPunto(t.t('punto_partenza'), _puntoMittente, () => _scegliPunto('mittente'), _togliPunti),
        if (id != 810)
          _rigaPunto(t.t('punto_arrivo'), _puntoDestinazione, () => _scegliPunto('destinazione'), _togliPunti),
      ],
    ]);
  }

  /// Senza point: il pulsante per sceglierlo. Con il point scelto (nota 373 V9): bannerino viola
  /// leggerissimo, come gli altri bannerini; toccandolo si cambia.
  /// Nota 461 V3: la X del punto. Come nel sito: il punto e la scelta della card si tolgono, cosi'
  /// il cliente puo' scegliere un altro servizio (anche a domicilio); le card restano tutte
  void _togliPunti() => setState(() {
        _puntoMittente = null;
        _puntoDestinazione = null;
        _servizio = null;
      });

  /// Nota 461 V3: logo della rete del punto (non sempre Poste), dal server come le altre immagini
  static const _loghiReti = {
    'dhl': 'dhl.png', 'fedex': 'fedex.png', 'ups': 'ups.png', 'poste-intplus': 'poste_italiane.png',
    'sda': 'poste_italiane.png', 'spediamopro-brt': 'brt.png', 'spediamopro-inpost': 'inpost.png',
    'spediamopro-sda': 'poste_italiane.png',
  };

  Widget _logoRete(Map<String, dynamic> punto) {
    final file = _loghiReti['${punto['rete'] ?? ''}'];
    if (file == null) return const Icon(Icons.place, color: Color(0xFF8E7CC3), size: 20);
    return Image.network('${Config.indirizzo}/static/img/corrieri/$file',
        height: 18,
        width: 28,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(Icons.place, color: Color(0xFF8E7CC3), size: 20));
  }

  Widget _rigaPunto(String etichetta, Map<String, dynamic>? punto, VoidCallback scegli, VoidCallback togli) {
    if (punto == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _pulsanteBordo(etichetta, _impegnato ? null : scegli, icona: Icons.place),
      );
    }
    const viola = Color(0xFF8E7CC3);
    final luogo = [punto['address'], [punto['zip_code'], punto['city']].where((v) => v != null && '$v'.isNotEmpty).join(' ')]
        .where((v) => v != null && '$v'.trim().isNotEmpty)
        .join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: _impegnato ? null : scegli,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: viola.withValues(alpha: 0.10),
            border: const Border(left: BorderSide(color: viola, width: 4)),
            borderRadius: Stile.angoli,
          ),
          child: Row(children: [
            _logoRete(punto),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(etichetta, style: TextStyle(color: Stile.grigio, fontSize: 12)),
                Text('${punto['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                if (luogo.isNotEmpty) Text(luogo, style: const TextStyle(fontSize: 12)),
              ]),
            ),
            const Icon(Icons.edit_outlined, color: viola, size: 18),
            // Nota 461 V3: la X per togliere il punto
            IconButton(
              tooltip: _t.t('togli_punto'),
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.close, color: Stile.grigio, size: 18),
              onPressed: _impegnato ? null : togli,
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _scegliData(void Function(String) imposta, String? attuale) async {
    // Nota 436 V2: il calendario parte sempre dal primo giorno utile del server
    final scelto = await CalendarioRitiro.scegli(context,
        primo: _primaData, ultimo: _ultimoRitiro, festivi: _festivi, attuale: attuale); // nota 648 V3
    if (scelto == null || !mounted) return;
    setState(() => imposta(scelto));
  }

  Future<void> _scegliOra(String chiave) async {
    final parti = (_orari[chiave] ?? '09:00').split(':');
    final scelta = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parti[0]), minute: int.parse(parti[1])),
      builder: (c, figlio) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: figlio!),
    );
    if (scelta == null) return;
    final nuovo = '${scelta.hour.toString().padLeft(2, '0')}:${scelta.minute.toString().padLeft(2, '0')}';
    // Nota 434 V6: «dalle» sempre prima di «alle», nella stessa fascia
    final dalle = chiave.endsWith('_alle') ? chiave.replaceFirst(RegExp(r'_alle$'), '_dalle') : chiave;
    final alle = chiave.endsWith('_dalle') ? chiave.replaceFirst(RegExp(r'_dalle$'), '_alle') : chiave;
    if (dalle != alle && _orari.containsKey(dalle) && _orari.containsKey(alle)) {
      final inizio = chiave == dalle ? nuovo : _orari[dalle]!;
      final fine = chiave == alle ? nuovo : _orari[alle]!;
      if (inizio.compareTo(fine) >= 0) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_t.t('orario_dalle_alle'), textAlign: TextAlign.center)));
        }
        return;
      }
    }
    setState(() => _orari[chiave] = nuovo);
  }

  Widget _riquadroOra(String etichetta, String chiave) => Expanded(
        child: InkWell(
          onTap: () => _scegliOra(chiave),
          child: InputDecorator(
            decoration: InputDecoration(labelText: etichetta, isDense: true),
            child: Text(_orari[chiave] ?? '', style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
      );

  Widget _passoRitiro() {
    final t = _t;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Nota 436 V2: niente «Data della spedizione»: la mette il programma (vedi _dataSpedizione)
      if (_portaAlPunto)
        Text('${t.t('porta_al_punto')} ${_puntoMittente?['name'] ?? ''}, ${_puntoMittente?['address'] ?? ''}',
            style: const TextStyle(fontSize: 14)),
      if (!_portaAlPunto) ...[
      // Nota 390: domanda e Si/No centrati
      Text(t.t('vuoi_ritiro'), textAlign: TextAlign.center, style: TextStyle(color: context.colori.testo, fontSize: 16)),
      const SizedBox(height: 6),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        ServizioRadio<bool>(
          valore: true,
          gruppo: _ritiro,
          testo: t.t('si'),
          onChanged: (v) => setState(() {
            _ritiro = v;
            _ritiroData ??= _primaData;
          }),
        ),
        const SizedBox(width: 64),
        ServizioRadio<bool>(
          valore: false,
          gruppo: _ritiro,
          testo: t.t('no'),
          onChanged: (v) => setState(() => _ritiro = v),
        ),
      ]),
      if (_ritiro == false) ...[
        Text(t.t('senza_ritiro_testo'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
        // Nota 434 V21: dove lasciarlo, solo come aiuto
        const SizedBox(height: 8),
        // Nota 617 V3: lo staff col corriere gia' scelto vede subito i punti qui sotto
        if (!Api.staff || _vettoreScelto() == null)
          _pulsanteBordo(t.t('vedi_punti_vicini'), _impegnato ? null : _mostraPuntiVicini, icona: Icons.place_outlined),
      ],
      if (Api.staff) _puntiDropStaff(), // nota 617 V3
      if (_ritiro == true) ...[
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _scegliData((v) => _ritiroData = v, _ritiroData),
          child: InputDecorator(
            decoration: _decorazione(t.t('giorno_ritiro'), 'ritiro_data')
                .copyWith(suffixIcon: Icon(Icons.calendar_today_outlined, size: 20, color: Stile.grigio)),
            child: Text(_data(_ritiroData), style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
        // Nota 436 V2: le richieste dopo le 11 passano al giorno lavorativo successivo
        const SizedBox(height: 6),
        Text(t.t('avviso_ore_11'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
        const SizedBox(height: 16),
        Row(children: [
          _riquadroOra(t.t('mattino_dalle'), 'ritiro_ora_mattino_dalle'),
          const SizedBox(width: 8),
          _riquadroOra(t.t('alle'), 'ritiro_ora_mattino_alle'),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _riquadroOra(t.t('pomeriggio_dalle'), 'ritiro_ora_pomeriggio_dalle'),
          const SizedBox(width: 8),
          _riquadroOra(t.t('alle'), 'ritiro_ora_pomeriggio_alle'),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          _riquadroOra(t.t('pronti_dalle'), 'ritiro_ora_pronti_dalle'),
          const SizedBox(width: 8),
          const Spacer(),
        ]),
        const SizedBox(height: 24),
        _campo(_puntoRitiro, t.t('punto_ritiro'), 'ritiro_punto', max: 25),
        _campo(_noteRitiro, t.t('note_ritiro'), 'ritiro_note'),
      ],
      ],
    ]);
  }

  /// Nota 434 V50 V35: etichetta grigia a sinistra, valore a destra
  Widget _riga(String etichetta, String valore, {bool forte = false, Widget? contenuto}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: forte ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
          SizedBox(
              width: 166,
              child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(etichetta, style: TextStyle(color: Stile.grigio, fontSize: 14)))),
          Expanded(
              child: contenuto ??
                  Text(valore,
                      style: TextStyle(
                          fontSize: forte ? 20 : 14,
                          fontWeight: forte ? FontWeight.w700 : FontWeight.normal,
                          color: forte ? Stile.verdeTesto : context.colori.testo))),
        ]),
      );

  /// Nota 530 V2: «Da» / «A» come nella scheda della spedizione (SpedizioniLato): nome in grassetto,
  /// poi nome del contatto, via, CAP citta' · nazione, telefono ed email
  Widget _latoRiepilogo(String etichetta, _Sezione s) {
    final societa = s.societa.text.trim();
    final nome = s.contatto.text.trim();
    return SpedizioniLato(
      etichetta: etichetta,
      nome: societa.isNotEmpty ? societa : nome,
      righe: [
        if (societa.isNotEmpty && nome != societa) nome,
        s.indirizzo.text.trim(),
        '${s.cap.text.trim()} ${s.citta.text.trim()}'.trim(),
        '${s.nazione?['nome'] ?? ''}'.trim(),
        s.telefono.text.trim(),
        s.email.text.trim().toLowerCase(),
      ],
    );
  }

  /// Titolo verde di un riquadro del riepilogo (es. «Ritiro»), come nella scheda della spedizione
  Widget _titoloRiquadro(String testo) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600)),
      );

  /// MOS a gruppi: 5557566 -> 555 7566
  static String _mosAGruppi(String v) => v.length == 7 ? '${v.substring(0, 3)} ${v.substring(3)}' : v;

  /// Nomi degli imballaggi scelti (senza ripetizioni)
  String _nomiImballaggi() {
    final tutti = ((_dati['imballaggi'] as List?) ?? []).cast<Map<String, dynamic>>();
    return {
      for (final c in _colli)
        if (c.imballaggio != null) '${tutti.where((i) => i['id'] == c.imballaggio).firstOrNull?['nome'] ?? ''}'.trim(),
    }.where((v) => v.isNotEmpty).join(' · ');
  }

  /// Numero col separatore della lingua (virgola, punto in inglese)
  String _numeroLingua(num v, {int decimali = 1}) {
    final testo = v.toStringAsFixed(decimali);
    return _t.lingua == 'en' ? testo : testo.replaceAll('.', ',');
  }

  /// Nota 434 V6: misure di ogni collo nel riepilogo (peso e L x P x H)
  // Nota 434 V29: il numero del collo solo se i colli sono piu' di uno
  String _misureColli() => [
        for (var i = 0; i < _colli.length; i++)
          '${_colli.length > 1 ? '${i + 1}) ' : ''}${_pesoTesto(_numero(_colli[i].peso))} kg'
              '${_numero(_colli[i].lunghezza) > 0 ? ' · ${_numeroLingua(_numero(_colli[i].lunghezza), decimali: 0)}'
                  '×${_numeroLingua(_numero(_colli[i].larghezza), decimali: 0)}'
                  '×${_numeroLingua(_numero(_colli[i].altezza), decimali: 0)} cm' : ''}',
      ].join('\n');

  /// Peso senza decimali inutili: 2 kg, 0,5 kg
  String _pesoTesto(double v) => _numeroLingua(v, decimali: v == v.roundToDouble() ? 0 : 1);

  /// Nota 434 V20: valore dichiarato per l'assicurazione (solo merce)
  double get _valoreAssicurato => _documenti ? 0 : (double.tryParse(_assicurazionePerServer) ?? 0);

  double get _costoAssicurazione => ((_prezzo?['costo_assicurazione'] as num?) ?? 0).toDouble();

  /// Nota 561: picco stagionale compreso nel prezzo, riga a parte nel riepilogo
  double get _costoPicco => ((_prezzo?['picco_stagionale'] as num?) ?? 0).toDouble();

  /// Imponibile senza l'assicurazione e il picco stagionale: tariffa, carburante e supplementi
  double get _costoSpedizione =>
      ((_prezzo?['sub_totale'] as num?) ?? 0).toDouble() - _costoAssicurazione - _costoPicco;

  Widget _rigaPuntoRiepilogo(String etichetta, Map<String, dynamic> p) {
    final parti = ['${p['name'] ?? ''}', '${p['address'] ?? ''}', '${p['zip_code'] ?? ''} ${p['city'] ?? ''}']
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(child: _riga(etichetta, parti.join('\n'))),
      IconButton(
        tooltip: _t.t('apri_mappa'),
        icon: Icon(Icons.place_outlined, size: 22, color: Stile.verdeTesto),
        onPressed: () => launchUrl(
            Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(parti.join(', '))}'),
            mode: LaunchMode.externalApplication),
      ),
    ]);
  }

  Widget _passoRiepilogo() {
    final t = _t;
    final p = _pagamento ?? {};
    final listino = (_prezzo?['totale'] as num?) ?? (_servizio?['totale'] as num?);
    // Nota 530 V2 (staff): piu' la differenza del fornitore scelto nel preventivo (es. 24,00 + 2,02)
    final totale = listino == null ? null : ((listino + _ricaricoAttivo) * 100).round() / 100;
    final colore = StrisciaServizio.daTesto(_servizio?['colore']);
    final imponibile = (_prezzo?['sub_totale'] as num?)?.toDouble() ?? 0;
    final iva = ((_prezzo?['importo_iva'] as num?) ?? 0).toDouble();
    // «IVA 22%»: la percentuale dal rapporto fra IVA e imponibile
    final percIva = imponibile > 0 && iva > 0 ? (iva / imponibile * 100).round() : null;
    // Nota 530 V2: ogni parte nel suo riquadro col bordo grigio, come la scheda della spedizione
    // (SpedizioniCard); nel riquadro in alto la data e il MOS al centro
    Widget riquadro(List<Widget> righe, {Widget? fascia, EdgeInsets? margine}) => Padding(
          padding: margine ?? const EdgeInsets.only(top: 16),
          child: SpedizioniCard(
            fascia: fascia,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: righe),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      riquadro(
        [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _toccabile(0, _latoRiepilogo(t.t('home_da'), _mitt))),
            const SizedBox(width: 12),
            Expanded(child: _toccabile(1, _latoRiepilogo(t.t('home_a'), _dest))),
          ]),
        ],
        fascia: SpedizioniFascia(
            data: _data(_dataSpedizione), numero: _mos == null ? null : _mosAGruppi(_mos!)),
        margine: EdgeInsets.zero,
      ),
      riquadro([
        // Nota 434 V29: il peso una volta sola: «Colli: 1» e subito sotto peso e misure
        _toccabile(
            2,
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _riga(t.t('colli_titolo'), '${_colli.length}'),
              if (_nomiImballaggi().isNotEmpty) _riga(t.t('imballaggio'), _nomiImballaggi()),
              _riga(t.t('peso_e_misure'), _misureColli()),
              if (_descrizione.text.trim().isNotEmpty) _riga(t.t('contenuto'), _descrizione.text.trim()),
              // Nota 434 V29: valore dichiarato per la dogana
              if (_fuoriUe) _riga(t.t('dogana_titolo'), _euro(_dogana.totale)),
              // Nota 434 V20: valore assicurato subito sotto il contenuto
              if (_valoreAssicurato > 0) _riga(t.t('valore_assicurato'), _euro(_valoreAssicurato)),
            ])),
        if (Api.staff && _solaLettura == null) const Divider(height: 16),
        // la lineetta sfumata del colore del servizio, poi il nome (il vettore il calcolo non lo da')
        _toccabile(
            3,
            _riga(t.t('servizio'), '',
            contenuto: Row(children: [
              Container(
                width: 18,
                height: 22,
                decoration: BoxDecoration(
                    gradient:
                        LinearGradient(colors: [colore, colore, colore.withValues(alpha: 0)], stops: const [0, 0.45, 1])),
              ),
              const SizedBox(width: 10),
              Expanded(
                  child:
                      _servizio == null && Api.staff
                          // Nota 632: bozza riaperta senza servizio: si sceglie toccando qui
                          ? Text(TestiAdmin.t('servizio_da_scegliere'),
                              style: const TextStyle(fontSize: 14, color: Stile.rosso, fontWeight: FontWeight.w600))
                          : Text('${_servizio?['nome'] ?? ''}', style: TextStyle(fontSize: 14, color: context.colori.testo))),
            ]))),
        // Nota 530: percorso rapido dal preventivo, il centro autorizzato si sceglie qui.
        // Nota 623: lo staff cambia il point anche dal riepilogo finale
        if ((_rapido || Api.staff) && _serviziPoint.contains(_servizio?['id'])) ...[
          const SizedBox(height: 8),
          if (_servizio?['id'] == 14 || _servizio?['id'] == 810)
            _rigaPunto(t.t('punto_partenza'), _puntoMittente, () => _puntoDalRiepilogo('mittente'),
                () => setState(() => _puntoMittente = null)),
          if (_servizio?['id'] != 810)
            _rigaPunto(t.t('punto_arrivo'), _puntoDestinazione, () => _puntoDalRiepilogo('destinazione'),
                () => setState(() => _puntoDestinazione = null)),
        ] else ...[
          // Nota 434 V21: la stessa icona della mappa della scheda della spedizione
          if (_puntoMittente != null) _rigaPuntoRiepilogo(t.t('punto_partenza'), _puntoMittente!),
          if (_puntoDestinazione != null) _rigaPuntoRiepilogo(t.t('punto_arrivo'), _puntoDestinazione!),
        ],
      ]),
      // Nota 530: percorso rapido, la scelta del ritiro (passo 5) sta nel riepilogo
      if (_rapido && !_portaAlPunto)
        riquadro([_passoRitiro()])
      else if (!_portaAlPunto)
        riquadro([
          _toccabile(4, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _titoloRiquadro(t.t('ritiro')),
          if (_ritiro == true) ...[
            _riga(t.t('giorno_ritiro'), _data(_ritiroData)),
            // Nota 434 V6: orari del ritiro
            _riga(t.t('orari_ritiro'),
                '${_orari['ritiro_ora_mattino_dalle']}–${_orari['ritiro_ora_mattino_alle']} · '
                '${_orari['ritiro_ora_pomeriggio_dalle']}–${_orari['ritiro_ora_pomeriggio_alle']}'),
            _riga(t.t('pronti_dalle'), '${_orari['ritiro_ora_pronti_dalle']}'),
            if (_puntoRitiro.text.trim().isNotEmpty) _riga(t.t('punto_ritiro'), _puntoRitiro.text.trim()),
          ] else
            _riga(t.t('ritiro'), t.t('no')),
          ])),
        ]),
      // Nota 434 V20: costo della spedizione e dell'assicurazione (imponibili), poi IVA e totale.
      // Nota 434 V50 V35: «Tariffa» al posto di «Costo della spedizione», «IVA 22%»
      riquadro([
        if (_prezzo != null) ...[
          _riga(t.t('tariffa'), _euro(_costoSpedizione)),
          if (_costoPicco > 0) _riga(etichettaPicco(_prezzo!, t.t)!, _euro(_costoPicco)),
          if (_costoAssicurazione > 0) _riga(t.t('assicurazione'), _euro(_costoAssicurazione)),
          if (iva > 0) _riga(percIva == null ? t.t('iva') : '${t.t('iva')} $percIva%', _euro(iva)),
          if (_ricaricoAttivo > 0) _riga(TestiAdmin.t('differenza_fornitore'), '+ ${_euro(_ricaricoAttivo)}'),
          const Divider(height: 20),
        ],
        _riga(t.t('totale'), _euro(totale), forte: true),
      ]),
      // Nota 510 V29: lo staff che genera subito sa prima cosa succede inviando
      if (Api.staff && HomeStaff.generaSubito)
        riquadro([
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(_fuoriUe ? Icons.info_outline : Icons.bolt, color: _fuoriUe ? Colors.orange.shade700 : Stile.verde),
            const SizedBox(width: 10),
            Expanded(
              child: Text(TestiAdmin.t(_fuoriUe
                  ? 'genera_avviso_dogana'
                  : (_fornitorePreventivo == null ? 'genera_avviso_fornitore' : 'genera_avviso'))),
            ),
          ]),
        ]),
      if (_servePagamento && _solaLettura == null) riquadro([
        Text(t.t('come_paghi'), style: TextStyle(color: Stile.grigio)),
        if (p['prepagato'] == true)
          RadioListTile<String>(
            contentPadding: EdgeInsets.zero,
            activeColor: Stile.verde,
            value: 'credito',
            groupValue: _metodo,
            title: Text(t.t('paga_credito')),
            subtitle: Text('${t.t('credito_residuo')} ${_euro(p['residuo'] as num?)}',
                style: TextStyle(color: p['sufficiente'] == true ? Stile.verdeTesto : Stile.rosso, fontSize: 12)),
            onChanged: p['sufficiente'] == true ? (v) => setState(() => _metodo = v) : null,
          ),
        RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          activeColor: Stile.verde,
          value: 'carta',
          groupValue: _metodo,
          title: Text(t.t('paga_carta')),
          onChanged: (v) => setState(() => _metodo = v),
        ),
        RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          activeColor: Stile.verde,
          value: 'bonifico',
          groupValue: _metodo,
          title: Text(t.t('paga_bonifico')),
          onChanged: (v) => setState(() => _metodo = v),
        ),
      ]),
    ]);
  }

  String _titoloPasso(int passo) {
    final t = _t;
    return [
      t.t('mittente'),
      t.t('destinatario'),
      t.t('colli_titolo'),
      t.t('servizi_disponibili'), // nota 434 V20
      t.t('ritiro'),
      t.t('riepilogo'),
    ][passo];
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final ultimo = _passo == _passi - 1;
    Widget contenuto;
    switch (_passo) {
      case 0:
        contenuto = _sezione('mitt', _mitt);
      case 1:
        contenuto = _sezione('dest', _dest);
      case 2:
        contenuto = _passoColli();
      case 3:
        contenuto = _passoServizio();
      case 4:
        contenuto = _passoRitiro();
      default:
        contenuto = _passoRiepilogo();
    }
    return PopScope(
      canPop: _passo == 0 && !_dalRiepilogo,
      onPopInvokedWithResult: (fatto, _) {
        // Nota 632: entrati dal riepilogo, la freccia torna al riepilogo (con i controlli)
        if (!fatto && _dalRiepilogo && !_impegnato) {
          _unTocco(_tornaAlRiepilogo);
        } else if (!fatto && _passo > 0 && !_impegnato) {
          _indietro();
        }
      },
      child: Scaffold(
        appBar: barraApp(context, titolo: t.t('nuova_spedizione')),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SafeArea(
            child: _dati.isEmpty && _attesa
                ? const Center(child: CircularProgressIndicator())
                // Nota 434 V24: come il sito, la bozza inviata o in lavorazione si puo' solo guardare
                : _solaLettura != null
                    ? ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFFFF9800)),
                            borderRadius: Stile.angoli,
                          ),
                          child: Row(children: [
                            const Icon(Icons.lock_outline, color: Color(0xFFFF9800)),
                            const SizedBox(width: 10),
                            Expanded(child: Text(_solaLettura!, style: TextStyle(color: context.colori.testo))),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        _passoRiepilogo(),
                      ])
                    : Column(children: [
                    // Nota 434 V50 V35: barra di avanzamento verde dentro i margini della pagina
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: LinearProgressIndicator(
                          value: (_passo + 1) / _passi,
                          minHeight: 4,
                          color: context.temaScuro ? Stile.verde : Stile.verdePulsanti,
                          backgroundColor: context.colori.bordo),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        children: [
                          // Nota 510 V8: staff, il cliente per cui si spedisce
                          if (_passo == 0) const RigaSocietaStaff(),
                          // Nota 373 V23: il passo sulla stessa riga dei due omini della rubrica
                          SizedBox(
                            height: 48,
                            child: Row(children: [
                              Expanded(
                                child: Text('${_passo + 1}/$_passi · ${_titoloPasso(_passo)}',
                                    style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 16)),
                              ),
                              if (_passo < 2)
                                IconButton(
                                  tooltip: t.t('scegli_da_rubrica'),
                                  iconSize: 28,
                                  icon: const Icon(Icons.people, color: Stile.verde),
                                  onPressed: _impegnato ? null : () => _scegliDaRubrica(_passo == 0 ? _mitt : _dest),
                                ),
                            ]),
                          ),
                          const SizedBox(height: 2),
                          contenuto,
                          if (_errore != null) ...[
                            const SizedBox(height: 16),
                            Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
                          ],
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: _dalRiepilogo && !ultimo
                          // Nota 632: entrati da una sezione del riepilogo, si torna li'
                          ? PulsanteInRilievo(
                              onPressed: _impegnato ? null : () => _unTocco(_tornaAlRiepilogo),
                              altezza: 46,
                              child: _impegnato
                                  ? const SizedBox(
                                      height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : Row(mainAxisSize: MainAxisSize.min, children: [
                                      const Icon(Icons.fact_check_outlined, size: 20),
                                      const SizedBox(width: 10),
                                      Text(TestiAdmin.t('torna_al_riepilogo'),
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                    ]),
                            )
                          : Row(children: [
                        // Nota 632: nel riepilogo dello staff niente «Indietro» (c'e' la freccia in alto)
                        if (_passo > 0 && !(ultimo && Api.staff)) ...[
                          Expanded(
                            child: _pulsanteBordo(t.t('indietro'), _impegnato ? null : _indietro),
                          ),
                          if (_passo != 3 || Api.staff) const SizedBox(width: 12),
                        ],
                        // Nota 617 V3: nel riepilogo dello staff tre pulsanti, Indietro · Salva · Genera
                        if (ultimo && Api.staff) ...[
                          Expanded(child: _pulsanteBordo(TestiAdmin.t('salva'), _impegnato ? null : () => _unTocco(_salvaInBozzaStaff))),
                          const SizedBox(width: 12),
                        ],
                        // Nota 434 V50 V35: «Avanti» e «Invia la richiesta» verdi in rilievo.
                        // Nota 510 V26: per lo staff anche nel passo 4 (il box non ha Spedisci)
                        if (_passo != 3 || Api.staff)
                        Expanded(
                          child: PulsanteInRilievo(
                            onPressed: _impegnato ? null : () => _unTocco(ultimo ? _invia : _avanti),
                            altezza: 46,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: _impegnato
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : FittedBox(
                                    fit: BoxFit.scaleDown,
                                    // Nota 510 V29: chi genera subito (senza dogana e col fornitore scelto) legge «Genera»
                                    child: Text(
                                        ultimo && _generaAllInvio ? TestiAdmin.t('genera') : t.t(ultimo ? 'invia_richiesta' : 'avanti'),
                                        maxLines: 1, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                  ),
                          ),
                        ),
                      ]),
                    ),
                  ]),
          ),
        ),
      ),
    );
  }
}

/// Rubrica del cliente con ricerca (contatti e indirizzi gia' usati).
class SceltaRubrica extends StatefulWidget {
  const SceltaRubrica({super.key, required this.voci, required this.testi});

  final List<Map<String, dynamic>> voci;
  final Testi testi;

  @override
  State<SceltaRubrica> createState() => SceltaRubricaStato();
}

class SceltaRubricaStato extends State<SceltaRubrica> {
  String _cerca = '';

  @override
  Widget build(BuildContext context) {
    final q = _cerca.toLowerCase();
    final elenco = widget.voci
        .where((v) =>
            q.isEmpty ||
            [v['societa_op'], v['contatto'], v['citta_op'], v['indirizzo_op']]
                .any((x) => '${x ?? ''}'.toLowerCase().contains(q)))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
            child: Row(children: [
              Expanded(
                child: TextField(
                  autofocus: true,
                  decoration: InputDecoration(
                      labelText: widget.testi.t('cerca_rubrica'), prefixIcon: const Icon(Icons.search), isDense: true),
                  onChanged: (v) => setState(() => _cerca = v.trim()),
                ),
              ),
              // Nota 373 V18: X per chiudere la rubrica, ben visibile
              IconButton(
                tooltip: widget.testi.t('chiudi'),
                iconSize: 30,
                icon: Icon(Icons.close, color: context.colori.testo),
                onPressed: () => Navigator.pop(context),
              ),
            ]),
          ),
          Expanded(
            child: elenco.isEmpty
                ? Center(child: Text(widget.testi.t('rubrica_vuota'), style: TextStyle(color: Stile.grigio)))
                : ListView.builder(
                    itemCount: elenco.length,
                    itemBuilder: (_, i) {
                      final v = elenco[i];
                      return ListTile(
                        dense: true,
                        leading: Icon(v['tipo'] == 'contatto' ? Icons.person : Icons.history, color: Stile.grigio),
                        // Nota 550: codice in verde accanto al nome (gli indirizzi gia' usati non ne hanno)
                        title: NomeConCodice(
                            nome: '${v['societa_op'] ?? v['contatto'] ?? ''}',
                            codice: v['tipo'] == 'contatto' ? '${v['codice'] ?? ''}' : ''),
                        subtitle: Text(
                            '${v['indirizzo_op'] ?? ''}, ${v['cap_op'] ?? ''} ${v['citta_op'] ?? ''} (${v['codice_nazione_op'] ?? ''})',
                            style: TextStyle(color: Stile.grigio, fontSize: 12)),
                        onTap: () => Navigator.pop(context, v),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Punti dei servizi Point, con la differenza di prezzo quando c'e'.
class _SceltaPunto extends StatelessWidget {
  const _SceltaPunto(
      {required this.punti,
      required this.testi,
      required this.euro,
      required this.titolo,
      this.nota,
      this.soloVedere = false});

  /// Nota 434 V21: riga in piu' sotto il titolo; elenco solo da guardare (porto io il pacco)
  final String? nota;
  final bool soloVedere;

  final String titolo;
  final List<Map<String, dynamic>> punti;
  final Testi testi;
  final String Function(num?) euro;

  @override
  Widget build(BuildContext context) {
    // Nota 530: la finestra non copre tutto lo schermo (si vede la pagina sopra) e ha la maniglia e
    // la X ben visibili in alto, fuori dall'elenco che scorre
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Stile.grigio.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(2)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titolo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600, fontSize: 16)),
                  // Nota 434 V21: i piu' vicini per primi
                  Text(testi.t('punti_ordinati'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
                  if (nota != null) ...[
                    const SizedBox(height: 4),
                    Text(nota!, style: TextStyle(color: Stile.grigio, fontSize: 12)),
                  ],
                ]),
              ),
            ),
            IconButton.filledTonal(
              tooltip: testi.t('chiudi'),
              iconSize: 26,
              style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  backgroundColor: Stile.verde.withValues(alpha: 0.14),
                  foregroundColor: Stile.verdeTesto),
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: punti.length,
            itemBuilder: (_, i) {
              final p = punti[i];
              final diff = p['differenza'] as num?;
              final km = p['km'] as num?;
              return ListTile(
                leading: const Icon(Icons.place, color: Stile.verde),
                title: Text('${p['name'] ?? ''}'),
                subtitle: Text(
                    '${km == null ? '' : '${kmTesto(km, testi.lingua)} · '}${p['address'] ?? ''}, ${p['zip_code'] ?? ''} ${p['city'] ?? ''}',
                    style: TextStyle(color: Stile.grigio, fontSize: 12)),
                // Nota 373 V9: «€ 1,20 in più», piu' grande e in grassetto (in meno non succede)
                trailing: diff == null || diff <= 0
                    ? null
                    : Text('${euro(diff)} ${testi.t('in_piu')}',
                        style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 15)),
                onTap: soloVedere ? null : () => Navigator.pop(context, p),
              );
            },
          ),
        ),
      ]),
    );
  }

  /// «1,2 km» (en: «1.2 km»)
  static String kmTesto(num km, String lingua) {
    final testo = km.toStringAsFixed(1);
    return '${lingua == 'en' ? testo : testo.replaceAll('.', ',')} km';
  }
}

/// Nota 470 V2: descrizione del contenuto dagli imballaggi dei colli, come il form del sito
/// (custom-form-colli.js): descrizioni senza doppioni unite da «, » nell'ordine dei colli; se non
/// stanno nei 15 caratteri vale [ultima] (quella dell'imballaggio appena scelto). Imballaggio
/// senza descrizione ([ultima] vuota): null, il campo non cambia.
String? descrizioneDaImballaggi(List<int?> colli, List<Map<String, dynamic>> imballaggi, String ultima) {
  if (ultima.isEmpty) return null;
  final elenco = <String>[];
  for (final id in colli) {
    final d = '${imballaggi.where((i) => i['id'] == id).firstOrNull?['descrizione_contenuto'] ?? ''}'.trim();
    if (d.isNotEmpty && !elenco.contains(d)) elenco.add(d);
  }
  var testo = elenco.join(', ');
  if (testo.isEmpty || testo.length > 15) testo = ultima;
  return testo.length > 15 ? testo.substring(0, 15) : testo;
}
