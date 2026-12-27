import 'dart:async';

import 'package:flutter/widgets.dart';

import '../servizi/api.dart';

/// Nota 550 V2: CAP e citta' sempre d'accordo, la stessa regola in tutta l'app (preventivo, nuova
/// spedizione, rubrica, ritiro, registrazione):
/// - dopo un CAP scritto a mano il campo Citta' propone solo le citta' di quel CAP ([capFiltro]);
/// - scelta prima la citta', il CAP si adegua (se la citta' ne ha piu' di uno si svuota e va scritto);
/// - CAP cambiato a mano con una citta' che non e' la sua: la citta' si svuota.
/// Il controllo e' quello del gestionale (Api.capCittaSbagliati); senza risposta non si blocca niente.
class AccordoCapCitta {
  AccordoCapCitta(
      {required this.cap,
      required this.citta,
      this.provincia,
      required this.nazione,
      required this.sbagliati,
      this.testoNonTrovato,
      this.pubblico = false});

  final TextEditingController cap;
  final TextEditingController citta;
  final TextEditingController? provincia;

  /// Codice ISO della nazione scelta
  final String Function() nazione;

  /// CAP e citta' in disaccordo: messaggio e campo da segnare in rosso ('cap' o 'citta')
  final void Function(String messaggio, String campo) sbagliati;

  /// Nota 725 V5: testo «CAP non trovato per questa città, controllalo» nella lingua dell'app, per il
  /// blocco del CAP che non esiste per la citta'; senza, vale il messaggio del server
  final String Function()? testoNonTrovato;

  String? _messaggio(({String? errore, bool avviso, bool nonTrovato}) esito) =>
      esito.errore == null ? null : (esito.nonTrovato ? testoNonTrovato?.call() : null) ?? esito.errore;

  /// Senza account (preventivo veloce, registrazione)
  final bool pubblico;

  Timer? _attesa;
  bool _chiuso = false;

  /// L'ultimo CAP deciso dal cliente nel campo CAP: solo questo filtra le citta'. Un CAP arrivato
  /// dalla rubrica o da una citta' scelta non filtra, se no non si potrebbe piu' cambiare citta'.
  String _capAMano = '';

  /// Nota 725 V2 / V3: CAP che blocca finche' resta questo (citta' scelta dal campo CAP senza CAP):
  /// solo se e' incompleto (Italia, meno di 5 cifre) o di un'altra provincia (nota 468). Cambiandolo si riparte.
  String? _capNonTrovato;
  String _messaggioCap = '';

  bool get capNonTrovato => _capNonTrovato != null && _capNonTrovato == cap.text.trim();

  /// Nota 725 V3: avviso sotto la casella (AvvisoCap), non blocca. Nota 725 V5: resta solo quando
  /// Google non conosce il CAP ma il gestionale non puo' dire che e' sbagliato; il CAP che non esiste
  /// per una citta' con piu' CAP (Milano con 20120) ora blocca
  final avviso = ValueNotifier<bool>(false);

  bool get _italia => const ['IT', 'ITA'].contains(nazione().trim().toUpperCase());

  String capFiltro() {
    final c = cap.text.trim();
    return c.isNotEmpty && c == _capAMano ? c : '';
  }

  void dispose() {
    _chiuso = true;
    _attesa?.cancel();
    avviso.dispose();
  }

  /// Suggerimento toccato nel campo Citta' ([daCitta]) o nel campo CAP
  void scelta(Map<String, dynamic> d, {required bool daCitta}) {
    _attesa?.cancel();
    String v(String k) => '${d[k] ?? ''}'.trim();
    _capNonTrovato = null;
    avviso.value = false;
    if (v('citta').isNotEmpty) citta.text = v('citta');
    if (v('cap').isNotEmpty) cap.text = v('cap');
    final prov = v('provincia');
    if (prov.isNotEmpty) provincia?.text = prov.length > 3 ? '' : prov.toUpperCase();
    if (!daCitta && v('cap').isEmpty) {
      // Nota 725 V2: citta' senza CAP scelta dal campo CAP: il numero scritto resta (non si cancella)
      if (v('scritto').isNotEmpty) cap.text = v('scritto');
      _capAMano = cap.text.trim();
      _messaggioCap = v('messaggio_cap');
      if (cap.text.trim().isEmpty) return;
      final capOra = cap.text.trim();
      if (_italia && RegExp(r'^\d{1,4}$').hasMatch(capOra)) {
        // Nota 725 V3: CAP incompleto (2012): resta un errore e blocca
        _segnaCapNonTrovato();
      } else {
        // Google non lo conosceva (20120) o il gestionale non lo trova per la citta': solo avviso
        if (d['scritto_fra_i_suggerimenti'] != true) avviso.value = true;
        _capDellaCitta();
      }
      return;
    }
    if (!daCitta) _capAMano = cap.text.trim();
    if (v('cap').isEmpty) controlla(svuota: cap);
    if (v('citta').isEmpty) controlla(svuota: citta);
  }

  void _segnaCapNonTrovato([String? messaggio]) {
    _capNonTrovato = cap.text.trim();
    _messaggioBlocco = messaggio ?? (_messaggioCap.isEmpty ? 'CAP incompleto, controllalo' : _messaggioCap);
    sbagliati(_messaggioBlocco, 'cap');
  }

  String _messaggioBlocco = '';

  /// Nota 725 V2 / V3: il CAP scritto resta. Di un'altra provincia per il gestionale (nota 468): rosso
  /// e blocco, senza cancellarlo. Non fra i CAP veri della citta': avviso. Senza risposta niente.
  Future<void> _capDellaCitta() async {
    final capOra = cap.text.trim();
    final cittaOra = citta.text.trim();
    final esito = await Api.capCittaEsito(cittaOra, capOra, nazione(), pubblico: pubblico);
    if (_chiuso || cap.text.trim() != capOra || citta.text.trim() != cittaOra) return;
    if (esito.errore != null) {
      // nota 725 V5: anche il CAP che non esiste per la citta' (20120 Milano) blocca qui
      avviso.value = false;
      _segnaCapNonTrovato(_messaggio(esito));
    } else if (esito.avviso) {
      avviso.value = true;
    }
  }

  /// Da chiamare a ogni modifica a mano del CAP
  void capScritto() {
    _attesa?.cancel();
    if (_capNonTrovato != null && _capNonTrovato != cap.text.trim()) _capNonTrovato = null;
    avviso.value = false; // nota 725 V3: si ricontrolla col CAP nuovo
    _capAMano = cap.text.trim();
    if (citta.text.trim().isEmpty || _capAMano.length < 4) return;
    _attesa = Timer(const Duration(milliseconds: 700), () => controlla(svuota: citta));
  }

  /// true se vanno d'accordo. Se no svuota [svuota] (decide il campo cambiato per ultimo) e avvisa.
  Future<bool> controlla({TextEditingController? svuota}) async {
    // Nota 725 V2: il CAP che Google non conosce blocca finche' non si corregge
    if (capNonTrovato) {
      _segnaCapNonTrovato(_messaggioBlocco.isEmpty ? null : _messaggioBlocco);
      return false;
    }
    final capOra = cap.text.trim();
    final cittaOra = citta.text.trim();
    final esito = await Api.capCittaEsito(cittaOra, capOra, nazione(), pubblico: pubblico);
    final messaggio = _messaggio(esito);
    // nel frattempo i campi sono cambiati: vale il controllo successivo
    if (_chiuso || cap.text.trim() != capOra || citta.text.trim() != cittaOra) return true;
    // Nota 725 V3: avviso solo se il server non blocca (V5: il CAP che non esiste ora blocca, come
    // l'altra provincia della 468: stesso comportamento)
    avviso.value = messaggio == null && esito.avviso;
    if (messaggio == null) return true;
    svuota?.clear();
    if (identical(svuota, citta)) provincia?.clear();
    sbagliati(messaggio, identical(svuota, citta) ? 'citta' : 'cap');
    return false;
  }
}
