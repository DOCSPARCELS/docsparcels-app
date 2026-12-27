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
      this.pubblico = false});

  final TextEditingController cap;
  final TextEditingController citta;
  final TextEditingController? provincia;

  /// Codice ISO della nazione scelta
  final String Function() nazione;

  /// CAP e citta' in disaccordo: messaggio e campo da segnare in rosso ('cap' o 'citta')
  final void Function(String messaggio, String campo) sbagliati;

  /// Senza account (preventivo veloce, registrazione)
  final bool pubblico;

  Timer? _attesa;
  bool _chiuso = false;

  /// L'ultimo CAP deciso dal cliente nel campo CAP: solo questo filtra le citta'. Un CAP arrivato
  /// dalla rubrica o da una citta' scelta non filtra, se no non si potrebbe piu' cambiare citta'.
  String _capAMano = '';

  /// Nota 725 V2: CAP scritto dal cliente che Google non conosce (citta' scelta dal campo CAP senza
  /// CAP): finche' resta questo, CAP rosso e niente calcolo o salvataggio. Cambiandolo si riparte.
  String? _capNonTrovato;
  String _messaggioCap = '';

  bool get capNonTrovato => _capNonTrovato != null && _capNonTrovato == cap.text.trim();

  String capFiltro() {
    final c = cap.text.trim();
    return c.isNotEmpty && c == _capAMano ? c : '';
  }

  void dispose() {
    _chiuso = true;
    _attesa?.cancel();
  }

  /// Suggerimento toccato nel campo Citta' ([daCitta]) o nel campo CAP
  void scelta(Map<String, dynamic> d, {required bool daCitta}) {
    _attesa?.cancel();
    String v(String k) => '${d[k] ?? ''}'.trim();
    _capNonTrovato = null;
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
      if (d['scritto_fra_i_suggerimenti'] != true) {
        // Google non conosce quel CAP (incompleto o inesistente, es. 20120): rosso subito
        _segnaCapNonTrovato();
      } else {
        _capDellaCitta();
      }
      return;
    }
    if (!daCitta) _capAMano = cap.text.trim();
    if (v('cap').isEmpty) controlla(svuota: cap);
    if (v('citta').isEmpty) controlla(svuota: citta);
  }

  void _segnaCapNonTrovato() {
    _capNonTrovato = cap.text.trim();
    sbagliati(_messaggioCap.isEmpty ? 'CAP incompleto o non trovato, controllalo' : _messaggioCap, 'cap');
  }

  /// Nota 725 V2: il CAP scritto c'era fra i suggerimenti (es. 00185 e poi «Roma»): resta se e' di
  /// quella citta' per il gestionale; se no rosso, senza cancellarlo. Senza risposta non si blocca.
  Future<void> _capDellaCitta() async {
    final capOra = cap.text.trim();
    final cittaOra = citta.text.trim();
    final messaggio = await Api.capCittaSbagliati(cittaOra, capOra, nazione(), pubblico: pubblico);
    if (messaggio == null || _chiuso || cap.text.trim() != capOra || citta.text.trim() != cittaOra) return;
    _segnaCapNonTrovato();
  }

  /// Da chiamare a ogni modifica a mano del CAP
  void capScritto() {
    _attesa?.cancel();
    if (_capNonTrovato != null && _capNonTrovato != cap.text.trim()) _capNonTrovato = null;
    _capAMano = cap.text.trim();
    if (citta.text.trim().isEmpty || _capAMano.length < 4) return;
    _attesa = Timer(const Duration(milliseconds: 700), () => controlla(svuota: citta));
  }

  /// true se vanno d'accordo. Se no svuota [svuota] (decide il campo cambiato per ultimo) e avvisa.
  Future<bool> controlla({TextEditingController? svuota}) async {
    // Nota 725 V2: il CAP che Google non conosce blocca finche' non si corregge
    if (capNonTrovato) {
      _segnaCapNonTrovato();
      return false;
    }
    final capOra = cap.text.trim();
    final cittaOra = citta.text.trim();
    final messaggio = await Api.capCittaSbagliati(cittaOra, capOra, nazione(), pubblico: pubblico);
    if (messaggio == null || _chiuso) return true;
    // nel frattempo i campi sono cambiati: vale il controllo successivo
    if (cap.text.trim() != capOra || citta.text.trim() != cittaOra) return true;
    svuota?.clear();
    if (identical(svuota, citta)) provincia?.clear();
    sbagliati(messaggio, identical(svuota, citta) ? 'citta' : 'cap');
    return false;
  }
}
