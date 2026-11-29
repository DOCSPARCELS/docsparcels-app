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
  });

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

class _IndirizzoGoogleState extends State<IndirizzoGoogle> {
  final _focus = FocusNode();
  Timer? _attesa;
  String _sessione = _nuovaSessione();
  String _ultimoScelto = '';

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
    if (testo.trim().length < 3 || nazione.length != 2 || testo == _ultimoScelto) return Future.value(const []);
    final esito = Completer<Iterable<Map<String, dynamic>>>();
    _attesa = Timer(const Duration(milliseconds: 400), () async {
      try {
        esito.complete(await Api.suggerimentiIndirizzo(testo, nazione, Testi.di(context).lingua, _sessione,
            pubblico: widget.pubblico));
      } catch (_) {
        esito.complete(const []);
      }
    });
    return esito.future;
  }

  Future<void> _scegli(Map<String, dynamic> s) async {
    try {
      final dati =
          await Api.dettaglioIndirizzo('${s['id']}', Testi.di(context).lingua, _sessione, pubblico: widget.pubblico);
      _sessione = _nuovaSessione();
      if (dati == null || !mounted) return;
      _ultimoScelto = '${dati['indirizzo'] ?? ''}';
      widget.scelto(dati);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => RawAutocomplete<Map<String, dynamic>>(
        textEditingController: widget.controller,
        focusNode: _focus,
        displayStringForOption: (s) => '${s['testo'] ?? ''}',
        optionsBuilder: (valore) => _cerca(valore.text),
        onSelected: _scegli,
        fieldViewBuilder: (_, controller, focus, __) => widget.campo(controller, focus),
        optionsViewBuilder: (context, scegli, opzioni) => Align(
          alignment: Alignment.topLeft,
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
      );
}
