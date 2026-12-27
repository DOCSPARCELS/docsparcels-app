import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';

/// Nota 434 V22: campo Indirizzo coi suggerimenti di Google, solo nella nazione gia' scelta.
/// Scegliendo un suggerimento arrivano via e civico, CAP, citta' e provincia ([scelto]).
/// [campo] disegna il TextField della schermata (stesse etichette e bordi rossi).
class IndirizzoGoogle extends StatefulWidget {
  const IndirizzoGoogle({
    super.key,
    required this.controller,
    required this.codiceNazione,
    required this.campo,
    required this.scelto,
    this.pubblico = false,
    this.localita = false,
    this.citta,
    this.cap,
  });

  /// Nota 550: campo Citta' col CAP gia' scritto: Google e l'elenco dei comuni propongono solo
  /// le citta' di quel CAP (in Italia; altrove il CAP non filtra). Vuoto = non filtra
  final String Function()? cap;

  /// Nota 530: campo Citta' del modulo. Se e' gia' scritta, Google propone solo le vie di quella
  /// citta' (il filtro lo fa il server; il CAP Google lo da' solo nel dettaglio del luogo)
  final TextEditingController? citta;

  /// Nota 510 V19: campi CAP e Citta': si suggeriscono zone postali e localita' (non le vie) e
  /// [scelto] riceve CAP, citta', provincia e nazione, come i campi del gestionale
  final bool localita;

  /// Nota 434 V30: senza account (registrazione nell'app)
  final bool pubblico;

  final TextEditingController controller;

  /// Codice ISO della nazione scelta ('IT', 'DE'...); vuoto = niente suggerimenti
  final String codiceNazione;
  final Widget Function(TextEditingController controller, FocusNode focus) campo;
  final ValueChanged<Map<String, dynamic>> scelto;

  @override
  State<IndirizzoGoogle> createState() => _IndirizzoGoogleState();
}

/// Nota 463 V2: Google non conosce il civico: si tiene quello scritto dal cliente, nella posizione
/// in cui l'ha scritto (davanti in alcuni paesi, dietro in Italia), come nel sito
/// Nota 463 V6: si guarda la parte prima della prima virgola: in «Via Roma 1, Marina» il civico
/// non e' in fondo al testo e prima si perdeva. Uguale a civicoScritto() del sito.
String conCivicoScritto(String indirizzo, String scritto) {
  if (indirizzo.isEmpty || RegExp(r'\d').hasMatch(indirizzo)) return indirizzo;
  final parte = scritto.split(',').first.trim().replaceAll(RegExp(r'[\s.;:\-/\\]+$'), '');
  final davanti = RegExp(r'^(\d+[A-Za-z]?(?:[/\-]\d*[A-Za-z]?)?)\s').firstMatch(parte)?.group(1);
  if (davanti != null) return '$davanti $indirizzo';
  final dietro = RegExp(r'\s(\d+(?:\s*[/\-]?\s*[A-Za-z0-9]{1,4})?)$').firstMatch(parte)?.group(1);
  return dietro != null ? '$indirizzo $dietro' : indirizzo;
}

class _IndirizzoGoogleState extends State<IndirizzoGoogle> {
  final _focus = FocusNode();
  Timer? _attesa;
  String _sessione = _nuovaSessione();
  String _ultimoScelto = '';

  /// Nota 463 V2: l'ultimo testo scritto dal cliente (la scelta lo sostituisce nel campo)
  String _scritto = '';

  /// Nota 725 V2: i suggerimenti mostrati per [_scritto] (per sapere se il CAP scritto c'era)
  List<Map<String, dynamic>> _opzioni = const [];

  /// Nota 715: durante la scelta i campi li scrive chi la riceve (es. solo «Newton» al posto di
  /// «Newton, MA, USA»): non e' una ricerca del cliente, se no l'elenco si riapre da solo
  bool _inScelta = false;

  static String _nuovaSessione() {
    final r = Random();
    return List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  @override
  void dispose() {
    _attesa?.cancel();
    _focus.dispose();
    super.dispose();
  }

  /// Aspetta che il cliente smetta di scrivere (meno chiamate a Google)
  Future<Iterable<Map<String, dynamic>>> _cerca(String testo) {
    _attesa?.cancel();
    final nazione = widget.codiceNazione.trim();
    // Nota 510 V19: si cerca solo se scrive il cliente (campo col focus), non quando il campo
    // viene riempito da un altro (CAP scelto che scrive la citta', rubrica, inverti)
    if (testo.trim().length < (widget.localita ? 2 : 3) || nazione.length != 2 || testo == _ultimoScelto ||
        !_focus.hasFocus || _inScelta) {
      return Future.value(const []);
    }
    _scritto = testo;
    final esito = Completer<Iterable<Map<String, dynamic>>>();
    _attesa = Timer(const Duration(milliseconds: 400), () async {
      try {
        final elenco = await Api.suggerimentiIndirizzo(testo, nazione, Testi.di(context).lingua, _sessione,
            pubblico: widget.pubblico,
            localita: widget.localita,
            citta: widget.citta?.text.trim(),
            cap: widget.cap?.call());
        _opzioni = elenco;
        esito.complete(elenco);
      } catch (_) {
        esito.complete(const []);
      }
    });
    return esito.future;
  }

  Future<void> _scegli(Map<String, dynamic> s) async {
    // Nota 510 V19: il testo del suggerimento messo nel campo dalla scelta non e' una nuova ricerca
    _ultimoScelto = '${s['testo'] ?? ''}';
    final testi = Testi.di(context);
    try {
      final dati = await Api.dettaglioIndirizzo('${s['id']}', testi.lingua, _sessione,
          pubblico: widget.pubblico, localita: widget.localita);
      _sessione = _nuovaSessione();
      if (!mounted) return;
      if (dati == null) {
        // Nota 725 V2: senza il dettaglio nel campo resta quello scritto, non il nome del suggerimento
        _rimettiScritto();
        return;
      }
      if (widget.localita) {
        // CAP e citta': chi riceve la scelta scrive i campi; l'indirizzo non si tocca
        dati.remove('indirizzo');
        // Nota 725 V2: una citta' senza CAP scelta dal campo CAP: nel CAP resta il numero scritto (la
        // scelta ci aveva messo il nome della citta'). Chi riceve sa se quel numero era fra i suggerimenti
        dati['scritto'] = _scritto;
        dati['scritto_fra_i_suggerimenti'] =
            _opzioni.any((o) => '${o['testo'] ?? ''}'.trim().toUpperCase() == _scritto.trim().toUpperCase());
        dati['messaggio_cap'] = testi.t('cap_incompleto'); // nota 725 V3: solo il CAP incompleto blocca
        if ('${dati['cap'] ?? ''}'.trim().isEmpty) _rimettiScritto();
        _scriviScelta(dati);
        // il testo appena scritto dalla scelta non fa ripartire la ricerca
        _ultimoScelto = widget.controller.text;
        return;
      }
      final indirizzo = conCivicoScritto('${dati['indirizzo'] ?? ''}', _scritto);
      dati['indirizzo'] = indirizzo;
      // scelto un luogo senza via (es. una citta'): nel campo resta quello scritto
      if (indirizzo.isEmpty && _scritto.isNotEmpty) widget.controller.text = _scritto;
      _ultimoScelto = indirizzo;
      _scriviScelta(dati);
    } catch (_) {
      if (mounted) _rimettiScritto();
    }
  }

  /// Nota 725 V2: nel campo torna il testo scritto dal cliente (la scelta ci aveva messo il suggerimento)
  void _rimettiScritto() {
    if (_scritto.isEmpty || widget.controller.text == _scritto) return;
    _inScelta = true;
    try {
      widget.controller.text = _scritto;
    } finally {
      _inScelta = false;
    }
    _ultimoScelto = _scritto;
  }

  void _scriviScelta(Map<String, dynamic> dati) {
    _inScelta = true;
    try {
      widget.scelto(dati);
    } finally {
      _inScelta = false;
    }
  }

  @override
  Widget build(BuildContext context) => RawAutocomplete<Map<String, dynamic>>(
        textEditingController: widget.controller,
        focusNode: _focus,
        displayStringForOption: (s) => '${s['testo'] ?? ''}',
        optionsBuilder: (valore) => _cerca(valore.text),
        onSelected: _scegli,
        fieldViewBuilder: (_, controller, focus, __) => widget.campo(controller, focus),
        optionsViewBuilder: (context, scegli, opzioni) => LayoutBuilder(
          // Nota 510 V19: il campo CAP e' stretto: la tendina e' larga almeno 260 (i campi larghi restano come sono)
          builder: (context, misure) => OverflowBox(
          alignment: Alignment.topLeft,
          maxWidth: widget.localita && misure.maxWidth < 260 ? 260 : misure.maxWidth,
          child: Material(
            elevation: 4,
            color: context.colori.card,
            shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: context.colori.bordo)),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 260, maxWidth: MediaQuery.of(context).size.width - 40),
              child: ListView(padding: EdgeInsets.zero, shrinkWrap: true, children: [
                for (final s in opzioni)
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.place_outlined, color: Stile.verdeTesto, size: 20),
                    title: Text('${s['testo'] ?? ''}'),
                    subtitle: '${s['sotto'] ?? ''}'.isEmpty
                        ? null
                        : Text('${s['sotto']}', style: TextStyle(color: Stile.grigio, fontSize: 12)),
                    onTap: () => scegli(s),
                  ),
                // regola di Google: il marchio accanto ai suggerimenti
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text('Google', textAlign: TextAlign.right, style: TextStyle(color: Stile.grigio, fontSize: 11)),
                ),
              ]),
            ),
          ),
          ),
        ),
      );
}
