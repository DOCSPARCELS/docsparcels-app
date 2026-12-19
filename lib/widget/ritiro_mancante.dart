import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import 'avvisi_ritiro.dart';
import 'icona_ritiro.dart';
import 'pulsanti.dart';

/// Nota 648: pop-up «Ritiro da prenotare» della home, per tutti i clienti: una spedizione generata senza
/// ritiro. Testi, giorni e orari arrivano dal server (gli stessi del sito). Dopo la risposta si richiede:
/// se c'e' anche un altro corriere da prenotare arriva il suo. Nota 648 V2: compare una volta al primo
/// accesso del giorno e una dalle 17; il server lo sa da [Api.ritiroMancanteVisto], mandato quando si apre.
class RitiroMancante {
  static bool _aperto = false;

  static Future<void> controlla(BuildContext context) async {
    if (_aperto) return;
    _aperto = true;
    try {
      while (context.mounted) {
        final dati = await Api.ritiroMancante();
        // solo sopra la home: se nel frattempo il cliente ha aperto altro, se ne riparla al ritorno
        if (dati == null || !context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
        final visto = Api.ritiroMancanteVisto(dati['id'] as int).then((_) => true, onError: (_) => false);
        await showDialog<void>(
            context: context, barrierDismissible: false, builder: (_) => PopupRitiroMancante(dati: dati));
        if (!await visto) return;
      }
    } on ErroreApi {
      // niente avviso adesso: la home resta com'e'
    } finally {
      _aperto = false;
    }
  }
}

class PopupRitiroMancante extends StatefulWidget {
  const PopupRitiroMancante({super.key, required this.dati});

  final Map<String, dynamic> dati;

  @override
  State<PopupRitiroMancante> createState() => _PopupRitiroMancanteState();
}

class _PopupRitiroMancanteState extends State<PopupRitiroMancante> {
  static const _ore = [
    'ritiro_ora_mattino_dalle', 'ritiro_ora_mattino_alle', 'ritiro_ora_pomeriggio_dalle',
    'ritiro_ora_pomeriggio_alle', 'ritiro_ora_pronti_dalle', //
  ];

  late final Map<String, String> _orari = {
    for (final k in _ore) k: '${(widget.dati['orari'] as Map?)?[k] ?? ''}'.trim(),
  };
  late final _punto = TextEditingController(text: '${(widget.dati['orari'] as Map?)?['ritiro_punto'] ?? ''}'.trim());
  late final List<Map<String, dynamic>> _giorni = ((widget.dati['giorni'] as List?) ?? []).cast<Map<String, dynamic>>();
  late String _giorno = '${_giorni.first['data']}';
  late bool _modifica = !_completo;
  bool _altraData = false, _attesa = false;
  bool _prenotato = false;
  String? _errore, _fatto;

  bool get _completo => _orari.values.every((v) => v.isNotEmpty) && _punto.text.trim().isNotEmpty;

  static String _iso(DateTime g) => g.toIso8601String().substring(0, 10);

  String _t(String chiave) => '${(widget.dati['testi'] as Map?)?[chiave] ?? ''}';

  @override
  void dispose() {
    _punto.dispose();
    super.dispose();
  }

  Future<void> _prenota() async {
    final t = Testi.di(context);
    if (!_completo) {
      setState(() {
        _modifica = true;
        _errore = _t('mancano');
      });
      return;
    }
    if (widget.dati['ups'] == true && !await confermaRitiroUps(context, testo: _t('ups'))) return;
    if (!mounted) return;
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final r = await Api.prenotaRitiroSpedizione(
          widget.dati['id'] as int, {..._orari, 'ritiro_data': _giorno, 'ritiro_punto': _punto.text.trim(), 'da_avviso': true});
      if (mounted) {
        setState(() {
          _prenotato = r['prenotato'] == true;
          _fatto = testoPulito('${r['messaggio'] ?? ''}');
        });
      }
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? t.errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  Future<void> _scegliOra(String chiave) async {
    final parti = (_orari[chiave]!.isEmpty ? '09:00' : _orari[chiave]!).split(':');
    final scelta = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parti[0]), minute: int.parse(parti[1])),
      builder: (c, figlio) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: figlio!),
    );
    if (scelta == null || !mounted) return;
    setState(() =>
        _orari[chiave] = '${scelta.hour.toString().padLeft(2, '0')}:${scelta.minute.toString().padLeft(2, '0')}');
  }

  Widget _ora(String etichetta, String chiave) => Expanded(
        child: InkWell(
          onTap: () => _scegliOra(chiave),
          child: InputDecorator(
            isEmpty: _orari[chiave]!.isEmpty,
            decoration: InputDecoration(labelText: etichetta, isDense: true),
            child: Text(_orari[chiave]!),
          ),
        ),
      );

  Widget _scelta(String testo, bool scelto, VoidCallback onTap) => Expanded(
        child: Material(
          color: scelto ? Stile.verdePulsanti : Colors.transparent,
          shape: RoundedRectangleBorder(
              borderRadius: Stile.angoli,
              side: BorderSide(color: scelto ? Stile.verdePulsanti : context.colori.bordoCampi)),
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              alignment: Alignment.center,
              child: Text(testo,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.25, color: scelto ? Colors.white : context.colori.testo)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colori;
    final d = widget.dati;
    final testo = TextStyle(fontSize: 14, height: 1.4, color: c.testo);
    final forte = testo.copyWith(fontWeight: FontWeight.w700);
    String luogo(String chi) =>
        ['nome', 'indirizzo', 'citta'].map((k) => '${(d[chi] as Map?)?[k] ?? ''}'.trim()).where((v) => v.isNotEmpty).join(', ');
    final mos = '${d['id']}';
    final numero = mos.length == 7 ? '${mos.substring(0, 3)} ${mos.substring(3)}' : mos;
    final servizio = '${d['servizio'] ?? ''}'.trim().isEmpty ? d['corriere'] : d['servizio'];
    final collo = '${d['collo'] ?? ''}';
    final altre = (d['altre'] as num?)?.toInt() ?? 0;
    final fatto = _fatto;
    final frase = _t('testo'), grassetto = _t('testo_forte');
    final inizio = grassetto.isEmpty ? -1 : frase.indexOf(grassetto);
    return PopScope(
      // «indietro» vale come «Non ora»; non durante la prenotazione
      canPop: !_attesa,
      child: AlertDialog(
        backgroundColor: c.fascia,
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
        actionsPadding: const EdgeInsets.all(18),
        title: Row(children: [
          IconTheme.merge(
              data: IconThemeData(color: context.temaScuro ? Colors.white : Stile.blu), child: const IconaRitiro(size: 34)),
          const SizedBox(width: 10),
          Expanded(
              child: Text(_t(_prenotato ? 'prenotato' : 'titolo'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.testo))),
        ]),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: fatto != null
                ? Text(fatto, style: testo)
                : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text.rich(
                        TextSpan(children: [
                          if (inizio < 0)
                            TextSpan(text: frase)
                          else ...[
                            TextSpan(text: frase.substring(0, inizio)),
                            TextSpan(text: grassetto, style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: frase.substring(inizio + grassetto.length)),
                          ],
                        ]),
                        style: testo),
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(vertical: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(borderRadius: Stile.angoli, border: Border.all(color: c.bordoCampi)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('MOS $numero · $servizio', style: forte),
                        Text('${_t('da')}: ${luogo('da')}', style: testo),
                        Text('${_t('a')}: ${luogo('a')}', style: testo),
                        if (collo.isNotEmpty) Text(collo, style: testo),
                        if (altre > 0) Text(_t('altre').replaceAll('{n}', '$altre'), style: testo),
                      ]),
                    ),
                    Text(_t('quando'), style: forte),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final g in _giorni.take(2)) ...[
                        _scelta('${g['testo']}'.replaceFirst(' ', '\n'), !_altraData && _giorno == g['data'], () => setState(() {
                              _altraData = false;
                              _giorno = '${g['data']}';
                            })),
                        const SizedBox(width: 8),
                      ],
                      _scelta(_t('altra_data'), _altraData, () => setState(() {
                            _altraData = true;
                          })),
                    ]),
                    if (_altraData) ...[
                      const SizedBox(height: 10),
                      Text(_t('limite'), style: TextStyle(fontSize: 12.5, color: c.testo)),
                      // i giorni fuori dall'elenco del server (oltre il limite, festivi) sono grigi
                      CalendarDatePicker(
                        initialDate: DateTime.parse(_giorno),
                        firstDate: DateTime.parse('${d['oggi']}'),
                        lastDate: DateTime.parse('${_giorni.last['data']}').add(const Duration(days: 31)),
                        selectableDayPredicate: (g) => _giorni.any((x) => x['data'] == _iso(g)),
                        onDateChanged: (g) => setState(() => _giorno = _iso(g)),
                      ),
                    ],
                    if (d['dopo_11'] == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(_t('dopo_11'),
                            style: TextStyle(fontSize: 12.5, color: context.temaScuro ? Stile.matita : const Color(0xFF8A6500))),
                      ),
                    const SizedBox(height: 12),
                    if (!_modifica)
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(_t('orari'), style: forte),
                            Text('${_t('mattino')} ${_orari[_ore[0]]} - ${_orari[_ore[1]]}', style: testo),
                            Text('${_t('pomeriggio')} ${_orari[_ore[2]]} - ${_orari[_ore[3]]}', style: testo),
                          ]),
                        ),
                        TextButton(
                            onPressed: () => setState(() => _modifica = true),
                            child: Text(_t('modifica'), style: TextStyle(color: Stile.verdeTesto))),
                      ])
                    else ...[
                      Text(_t('orari'), style: forte),
                      for (final (nome, k) in [(_t('mattino'), 0), (_t('pomeriggio'), 2)]) ...[
                        const SizedBox(height: 10),
                        Row(children: [
                          _ora('$nome, ${_t('dalle')}', _ore[k]),
                          const SizedBox(width: 8),
                          _ora(_t('alle'), _ore[k + 1]),
                        ]),
                      ],
                      const SizedBox(height: 10),
                      Row(children: [
                        _ora(_t('pronti'), _ore[4]),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _punto,
                            maxLength: 25,
                            decoration: InputDecoration(labelText: _t('punto'), isDense: true, counterText: ''),
                          ),
                        ),
                      ]),
                    ],
                    if (_errore != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(_errore!,
                            style: TextStyle(fontSize: 13, color: context.temaScuro ? Stile.rossoLeggero : Stile.rosso)),
                      ),
                  ]),
          ),
        ),
        actions: [
          if (fatto != null)
            PulsanteInRilievo(
                onPressed: () => Navigator.pop(context), child: Text(Testi.di(context).t('ok')))
          else if (_attesa)
            Column(children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 10),
              Text(_t('attendi'), style: testo),
            ])
          else
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), padding: EdgeInsets.zero),
                  onPressed: () => Navigator.pop(context),
                  child: Text(_t('non_ora')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: PulsanteInRilievo(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: _prenota,
                  child: FittedBox(child: Text(_t('prenota'))),
                ),
              ),
            ]),
        ],
      ),
    );
  }
}
