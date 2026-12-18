import 'dart:async';

import 'package:flutter/material.dart';

import '../schermate/preventivo.dart' show SchermataPreventivo;
import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import 'barra_staff.dart';
import 'per_cliente.dart';
import 'testi_admin.dart';

/// Nota 623: i preventivi salvati (dal piu' nuovo), con ricerca, periodo e numero dei risultati.
/// Toccandone uno si riapre per conto del suo cliente: si modifica, si risalva o si spedisce.
class SchermataPreventiviStaff extends StatefulWidget {
  const SchermataPreventiviStaff({super.key});

  @override
  State<SchermataPreventiviStaff> createState() => _SchermataPreventiviStaffState();
}

class _SchermataPreventiviStaffState extends State<SchermataPreventiviStaff> {
  final _cerca = TextEditingController();
  final _scorrimento = ScrollController();
  final List<Map<String, dynamic>> _righe = [];
  int _pagina = 0;
  int _pagine = 1;
  int _totale = 0;
  bool _attesa = false;
  bool _apertura = false;
  String? _errore;
  DateTimeRange? _periodo;
  Timer? _ritardo;
  int _giro = 0;

  @override
  void initState() {
    super.initState();
    _ricarica();
  }

  @override
  void dispose() {
    _ritardo?.cancel();
    _cerca.dispose();
    _scorrimento.dispose();
    super.dispose();
  }

  static String _iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _breve(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${(d.year % 100).toString().padLeft(2, '0')}';

  Future<void> _ricarica() async {
    _giro++;
    setState(() {
      _righe.clear();
      _pagina = 0;
      _pagine = 1;
      _totale = 0;
      _errore = null;
      _attesa = false;
    });
    await _caricaAltri();
  }

  Future<void> _caricaAltri() async {
    if (_attesa || _pagina >= _pagine) return;
    final giro = _giro;
    setState(() => _attesa = true);
    try {
      final r = await Api.preventiviStaff(
          cerca: _cerca.text.trim(),
          pagina: _pagina + 1,
          dataDa: _periodo == null ? null : _iso(_periodo!.start),
          dataA: _periodo == null ? null : _iso(_periodo!.end));
      if (!mounted || giro != _giro) return;
      setState(() {
        _righe.addAll(((r['preventivi'] as List?) ?? []).cast<Map<String, dynamic>>());
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
        _totale = (r['totale'] as int?) ?? _righe.length;
      });
    } on ErroreApi catch (e) {
      if (mounted && giro == _giro) setState(() => _errore = e.messaggio ?? TestiAdmin.t('errore_caricamento'));
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  void _cercaCambiata(String _) {
    _ritardo?.cancel();
    _ritardo = Timer(const Duration(milliseconds: 500), _ricarica);
  }

  Future<void> _scegliPeriodo() async {
    final oggi = DateTime.now();
    final scelto = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime(oggi.year, oggi.month, oggi.day),
      initialDateRange: _periodo,
      helpText: Testi.di(context).t('filtro_data'),
    );
    if (scelto == null || !mounted) return;
    setState(() => _periodo = scelto);
    _ricarica();
  }

  /// Riapre il preventivo per conto del suo cliente (o dell'occasionale)
  Future<void> _apri(Map<String, dynamic> riga) async {
    if (_apertura) return;
    setState(() => _apertura = true);
    try {
      final dati = await Api.preventivoStaff(riga['id'] as int);
      if (!mounted) return;
      final cliente = ((dati['cliente'] as Map?) ?? {'codice': SchermataSceltaCliente.codiceOccasionale})
          .cast<String, dynamic>();
      if (cliente['codice'] == SchermataSceltaCliente.codiceOccasionale) {
        cliente['societa_op'] = TestiAdmin.t('occasionale');
      }
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SchermataSceltaCliente(
              titolo: TestiAdmin.t('preventivo'),
              cliente: cliente,
              occasionale: true,
              poi: () => SchermataPreventivo(preventivo: dati))));
      if (mounted) _ricarica();
    } on ErroreApi catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.messaggio ?? TestiAdmin.t('errore_caricamento'))));
      }
    } finally {
      if (mounted) setState(() => _apertura = false);
    }
  }

  bool get _filtrato => _periodo != null || _cerca.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final conteggio = Text(
        _totale == 1 ? TestiAdmin.t('un_preventivo') : TestiAdmin.t('n_preventivi').replaceAll('{n}', TestiAdmin.migliaia(_totale)),
        style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 14));
    return Scaffold(
      appBar: barraApp(context, titolo: TestiAdmin.t('preventivi'), azioni: const [LenteTrova()]),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _cerca,
                  onChanged: _cercaCambiata,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _ricarica(),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: TestiAdmin.t('cerca_preventivo'),
                    hintStyle: TextStyle(fontSize: 13, color: Stile.grigio),
                    suffixIcon: _cerca.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _cerca.clear();
                              _ricarica();
                            }),
                  ),
                ),
              ),
              IconButton(
                tooltip: t.t('filtro_data'),
                onPressed: _scegliPeriodo,
                icon: Icon(Icons.date_range, color: _periodo == null ? Stile.grigio : Stile.verde),
              ),
            ]),
          ),
          // periodo a sinistra, numero dei risultati a destra (come le Spedizioni)
          if (_periodo != null || (_filtrato && !_attesa && _errore == null))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(children: [
                if (_periodo != null)
                  InputChip(
                    shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                    side: const BorderSide(color: Stile.verde),
                    label: Text('${_breve(_periodo!.start)} – ${_breve(_periodo!.end)}',
                        style: TextStyle(color: Stile.verdeTesto)),
                    onPressed: _scegliPeriodo,
                    deleteIcon: const Icon(Icons.close, size: 18, color: Stile.verde),
                    onDeleted: () {
                      setState(() => _periodo = null);
                      _ricarica();
                    },
                  ),
                const Spacer(),
                if (_filtrato && !_attesa && _errore == null) conteggio,
              ]),
            ),
          if (_apertura) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _elenco(t)),
        ]),
      ),
    );
  }

  Widget _elenco(Testi t) {
    if (_errore != null && _righe.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_errore!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _ricarica, child: Text(t.t('riprova'))),
          ]),
        ),
      );
    }
    if (_righe.isEmpty) {
      return _attesa
          ? const Center(child: CircularProgressIndicator())
          : Center(child: Text(TestiAdmin.t('nessun_preventivo'), style: TextStyle(color: Stile.grigio)));
    }
    final altri = _pagina < _pagine;
    return RefreshIndicator(
      onRefresh: _ricarica,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (altri && n.metrics.pixels > n.metrics.maxScrollExtent - 300) _caricaAltri();
          return false;
        },
        child: ListView.separated(
          controller: _scorrimento,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: _righe.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 14),
          itemBuilder: (_, i) {
            if (i == _righe.length) {
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: _attesa
                      ? const CircularProgressIndicator()
                      : Text(TestiAdmin.xDiY(_righe.length, _totale), style: TextStyle(color: Stile.grigio, fontSize: 13)),
                ),
              );
            }
            return _card(t, _righe[i]);
          },
        ),
      ),
    );
  }

  Widget _card(Testi t, Map<String, dynamic> r) {
    String v(String k) => '${r[k] ?? ''}'.trim();
    String luogo(String pre, String nome) => [
          Api.nomeProprio(v(nome)),
          [v('${pre}_cap'), Api.nomeProprio(v('${pre}_citta'))].where((x) => x.isNotEmpty).join(' '),
        ].where((x) => x.isNotEmpty).join(' · ');
    Color? colore;
    final c = v('colore_servizio').replaceFirst('#', '');
    if (c.length == 6) colore = Color(int.tryParse('FF$c', radix: 16) ?? 0xFF1A6B3C);
    final cliente = v('cliente');
    return Material(
      color: context.colori.card,
      shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: context.colori.bordo)),
      child: InkWell(
        borderRadius: Stile.angoli,
        onTap: () => _apri(r),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('n. ${v('id')}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(width: 8),
              Text(v('data'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
              const Spacer(),
              Flexible(
                child: Text(cliente == SchermataSceltaCliente.codiceOccasionale ? TestiAdmin.t('occasionale') : cliente,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Stile.grigio, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(luogo('mitt', 'mittente'), style: const TextStyle(fontSize: 14)),
            Icon(Icons.arrow_downward, size: 14, color: Stile.grigio),
            Text(luogo('dest', 'destinatario'), style: const TextStyle(fontSize: 14)),
            if (v('servizio').isNotEmpty || r['totale'] != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                if (v('servizio').isNotEmpty)
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: (colore ?? Stile.verdePulsanti).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(v('servizio'),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colore ?? Stile.verdeTesto)),
                    ),
                  ),
                const Spacer(),
                if (r['totale'] != null)
                  Text('€ ${(r['totale'] as num).toStringAsFixed(2).replaceAll('.', ',')}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}
