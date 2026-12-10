import 'dart:async';

import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import 'testi_admin.dart';

/// Nota 510 V8: i filtri della ricerca spedizioni del gestionale (lista spedizioni), copiati uguali:
/// Anno e Mese (diventano il periodo Da/A, come nel gestionale), Vettore, Cliente, Stato, FT,
/// Incassata, Pagamento. Da/A restano nel calendario accanto alla ricerca, come per i clienti.
class FiltriSpedizioni extends StatefulWidget {
  const FiltriSpedizioni({super.key, required this.attuali});

  final Map<String, String> attuali;

  /// null = chiuso senza applicare
  static Future<({Map<String, String> filtri, DateTimeRange? periodo})?> apri(
          BuildContext context, Map<String, String> attuali) =>
      showModalBottomSheet<({Map<String, String> filtri, DateTimeRange? periodo})>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        builder: (_) => FiltriSpedizioni(attuali: attuali),
      );

  @override
  State<FiltriSpedizioni> createState() => _FiltriSpedizioniState();
}

class _FiltriSpedizioniState extends State<FiltriSpedizioni> {
  static const _mesi = [
    'Gennaio', 'Febbraio', 'Marzo', 'Aprile', 'Maggio', 'Giugno',
    'Luglio', 'Agosto', 'Settembre', 'Ottobre', 'Novembre', 'Dicembre'
  ];

  late final Map<String, String> _f = {...widget.attuali};
  final _cliente = TextEditingController();
  final _stato = TextEditingController();
  int? _anno;
  int? _mese;
  List<String> _vettori = [];
  List<Map<String, dynamic>> _termini = [];

  @override
  void initState() {
    super.initState();
    _cliente.text = _f['cliente_societa'] ?? _f['cliente_testo'] ?? '';
    _stato.text = _f['stato'] ?? '';
    Api.filtriSpedizioniStaff().then((v) {
      if (!mounted) return;
      setState(() {
        _vettori = ((v['vettori'] as List?) ?? []).map((x) => '$x').toList();
        _termini = ((v['termini_pagamento'] as List?) ?? []).cast<Map<String, dynamic>>();
      });
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _cliente.dispose();
    _stato.dispose();
    super.dispose();
  }

  void _metti(String chiave, String? valore) =>
      setState(() => valore == null || valore.isEmpty ? _f.remove(chiave) : _f[chiave] = valore);

  void _applica() {
    // il testo del cliente scritto a mano (senza sceglierlo dall'elenco) e' una ricerca libera
    final cliente = _cliente.text.trim();
    if (cliente.isEmpty) {
      _f.remove('cliente_codice');
      _f.remove('cliente_societa');
      _f.remove('cliente_testo');
    } else if (_f['cliente_societa'] != cliente) {
      _f.remove('cliente_codice');
      _f.remove('cliente_societa');
      _f['cliente_testo'] = cliente;
    }
    _metti('stato', _stato.text.trim());
    DateTimeRange? periodo;
    if (_anno != null) {
      periodo = _mese == null
          ? DateTimeRange(start: DateTime(_anno!), end: DateTime(_anno!, 12, 31))
          : DateTimeRange(start: DateTime(_anno!, _mese!), end: DateTime(_anno!, _mese! + 1, 0));
    }
    Navigator.pop(context, (filtri: Map<String, String>.from(_f), periodo: periodo));
  }

  Widget _tendina<T>(String etichetta, T? valore, List<(T?, String)> voci, void Function(T?) cambia) =>
      DropdownButtonFormField<T>(
        initialValue: valore,
        isExpanded: true,
        decoration: InputDecoration(labelText: etichetta, isDense: true),
        items: [for (final (v, testo) in voci) DropdownMenuItem<T>(value: v, child: Text(testo))],
        onChanged: cambia,
      );

  @override
  Widget build(BuildContext context) {
    final oggi = DateTime.now();
    final siNo = <(String?, String)>[(null, TestiAdmin.t('tutte')), ('si', TestiAdmin.t('si')), ('no', TestiAdmin.t('no'))];
    const spazio = SizedBox(height: 12);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(TestiAdmin.t('filtri'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            spazio,
            Row(children: [
              Expanded(
                child: _tendina<int>(TestiAdmin.t('anno'), _anno, [
                  (null, TestiAdmin.t('tutti')),
                  for (var a = oggi.year; a >= 2016; a--) (a, '$a'),
                ], (v) => setState(() => _anno = v)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _tendina<int>(TestiAdmin.t('mese'), _mese, [
                  (null, TestiAdmin.t('tutti')),
                  for (var m = 1; m <= 12; m++) (m, _mesi[m - 1]),
                ], (v) => setState(() => _mese = v)),
              ),
            ]),
            spazio,
            _tendina<String>(TestiAdmin.t('vettore'), _vettori.contains(_f['vettore']) ? _f['vettore'] : null, [
              (null, TestiAdmin.t('tutti')),
              for (final v in _vettori) (v, v),
            ], (v) => _metti('vettore', v)),
            spazio,
            _CampoCliente(
              controller: _cliente,
              scelto: (c) => setState(() {
                _f['cliente_codice'] = '${c['codice_cliente'] ?? ''}';
                _f['cliente_societa'] = '${c['societa'] ?? ''}';
                _f.remove('cliente_testo');
              }),
            ),
            spazio,
            TextField(controller: _stato, decoration: InputDecoration(labelText: TestiAdmin.t('stato'), isDense: true)),
            spazio,
            Row(children: [
              Expanded(child: _tendina<String>(TestiAdmin.t('ft'), _f['fatturata'], siNo, (v) => _metti('fatturata', v))),
              const SizedBox(width: 12),
              Expanded(
                  child: _tendina<String>(TestiAdmin.t('incassata'), _f['incassata'], siNo, (v) => _metti('incassata', v))),
            ]),
            spazio,
            _tendina<String>(
                TestiAdmin.t('pagamento'),
                _termini.any((x) => '${x['id']}' == _f['termini']) ? _f['termini'] : null,
                [
                  (null, TestiAdmin.t('tutti')),
                  for (final x in _termini) ('${x['id']}', '${x['nome']}'),
                ],
                (v) => _metti('termini', v)),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(context, (filtri: <String, String>{}, periodo: null)),
                  child: Text(TestiAdmin.t('pulisci')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: _applica, child: Text(TestiAdmin.t('applica')))),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Cliente: si scrive e si sceglie dai suggerimenti del gestionale (come il campo «Cliente...»)
class _CampoCliente extends StatefulWidget {
  const _CampoCliente({required this.controller, required this.scelto});

  final TextEditingController controller;
  final void Function(Map<String, dynamic>) scelto;

  @override
  State<_CampoCliente> createState() => _CampoClienteState();
}

class _CampoClienteState extends State<_CampoCliente> {
  List<Map<String, dynamic>> _suggerimenti = [];
  Timer? _ritardo;

  @override
  void dispose() {
    _ritardo?.cancel();
    super.dispose();
  }

  void _cambiato(String testo) {
    _ritardo?.cancel();
    if (testo.trim().length < 2) {
      setState(() => _suggerimenti = []);
      return;
    }
    _ritardo = Timer(const Duration(milliseconds: 400), () async {
      try {
        final r = await Api.suggerimentiClienti(testo.trim());
        if (mounted) setState(() => _suggerimenti = r.where((x) => '${x['codice_cliente'] ?? ''}'.isNotEmpty).take(8).toList());
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: widget.controller,
          onChanged: _cambiato,
          decoration: InputDecoration(labelText: TestiAdmin.t('cliente'), isDense: true),
        ),
        for (final c in _suggerimenti)
          ListTile(
            dense: true,
            title: Text('${c['societa'] ?? ''}'),
            subtitle: Text([c['citta'], c['codice_cliente']].where((v) => v != null && '$v'.isNotEmpty).join(' · ')),
            onTap: () {
              widget.controller.text = '${c['societa'] ?? ''}';
              widget.scelto(c);
              setState(() => _suggerimenti = []);
            },
          ),
      ]);
}
