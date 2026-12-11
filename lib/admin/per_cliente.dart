import 'dart:async';

import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import 'barra_staff.dart';
import 'testi_admin.dart';

/// Nota 510 V8/V9: Nuova spedizione e Preventivo dello staff sono le schermate dei clienti.
/// Il primo campo e' la Societa': scelto il cliente, la schermata dei clienti lavora per conto
/// suo (Api.perCliente: anagrafica, rubrica, imballaggi e prezzi del cliente).
/// Con [cliente] gia' scelto (scheda del contatto) si apre subito la schermata.
class SchermataSceltaCliente extends StatefulWidget {
  const SchermataSceltaCliente(
      {super.key, required this.titolo, required this.poi, this.cliente, this.occasionale = false});

  final String titolo;

  /// Nota 510 V12: Preventivo anche per un occasionale (senza codice cliente): come nel gestionale,
  /// servizi e listini predefiniti. Il server lo riconosce dal codice «occasionale».
  final bool occasionale;
  static const codiceOccasionale = 'occasionale';
  final Widget Function() poi;
  final Map<String, dynamic>? cliente;

  @override
  State<SchermataSceltaCliente> createState() => _SchermataSceltaClienteState();
}

class _SchermataSceltaClienteState extends State<SchermataSceltaCliente> {
  List<Map<String, dynamic>> _trovati = [];
  bool _attesa = false;
  String _testo = '';
  Timer? _ritardo;

  @override
  void dispose() {
    _ritardo?.cancel();
    super.dispose();
  }

  void _cambiato(String v) {
    _testo = v.trim();
    _ritardo?.cancel();
    if (_testo.length < 2) {
      setState(() => _trovati = []);
      return;
    }
    _ritardo = Timer(const Duration(milliseconds: 400), _cerca);
  }

  Future<void> _cerca() async {
    final testo = _testo;
    setState(() => _attesa = true);
    try {
      final r = await Api.contattiStaff(testo);
      if (!mounted || testo != _testo) return;
      setState(() => _trovati = ((r['contatti'] as List?) ?? []).cast<Map<String, dynamic>>());
    } on ErroreApi catch (_) {
      if (mounted) setState(() => _trovati = []);
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  void _scegli(Map<String, dynamic> c) => Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => ConCliente(cliente: c, child: widget.poi())));

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    if (widget.cliente != null) return ConCliente(cliente: widget.cliente!, child: widget.poi());
    return Scaffold(
      appBar: barraApp(context, titolo: widget.titolo, azioni: const [LenteTrova()]),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(
                  labelText: TestiAdmin.t('societa'),
                  hintText: TestiAdmin.t('societa_suggerimento'),
                  prefixIcon: const Icon(Icons.business)),
              onChanged: _cambiato,
            ),
          ),
          if (_attesa) const LinearProgressIndicator(minHeight: 2),
          // Nota 510 V12: la Società si puo' lasciare vuota: «Occasionale»
          if (widget.occasionale)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Material(
                color: Stile.verde.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                    borderRadius: Stile.angoli, side: BorderSide(color: Stile.verde.withValues(alpha: 0.4))),
                child: ListTile(
                  leading: Icon(Icons.person_outline, color: Stile.verdeTesto),
                  title: Text(TestiAdmin.t('occasionale'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Stile.verdeTesto)),
                  subtitle: Text(TestiAdmin.t('occasionale_spiegazione'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
                  trailing: Icon(Icons.chevron_right, color: Stile.grigio, size: 20),
                  onTap: () => _scegli({
                    'codice': SchermataSceltaCliente.codiceOccasionale,
                    'societa_op': TestiAdmin.t('occasionale'),
                  }),
                ),
              ),
            ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: _trovati.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: context.colori.bordo),
              itemBuilder: (_, i) {
                final c = _trovati[i];
                String v(String k) => '${c[k] ?? ''}'.trim();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  minVerticalPadding: 12,
                  title: Text(Api.nomeProprio(v('societa_op')),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      [Api.nomeProprio(v('contatto')), Api.nomeProprio(v('citta_op')), v('codice_nazione_op')]
                          .where((x) => x.isNotEmpty)
                          .join(' · '),
                      style: TextStyle(color: Stile.grigio, fontSize: 13)),
                  trailing: Icon(Icons.chevron_right, color: Stile.grigio, size: 20),
                  onTap: () => _scegli(c),
                );
              },
            ),
          ),
          if (_trovati.isEmpty && !_attesa && !(widget.occasionale && _testo.length < 2))
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Text(_testo.length < 2 ? TestiAdmin.t('scrivi_societa') : t.t('rubrica_vuota'),
                  style: TextStyle(color: Stile.grigio)),
            ),
        ]),
      ),
    );
  }
}

/// Finche' la schermata e' aperta le chiamate dell'area cliente vanno per conto di [cliente]
class ConCliente extends StatefulWidget {
  const ConCliente({super.key, required this.cliente, required this.child});

  final Map<String, dynamic> cliente;
  final Widget child;

  @override
  State<ConCliente> createState() => _ConClienteState();
}

class _ConClienteState extends State<ConCliente> {
  late final String _codice = '${widget.cliente['codice'] ?? ''}';
  String? _primaCodice;
  String? _primaNome;

  @override
  void initState() {
    super.initState();
    _primaCodice = Api.perCliente;
    _primaNome = Api.nomePerCliente;
    Api.perCliente = _codice;
    Api.nomePerCliente = '${widget.cliente['societa_op'] ?? widget.cliente['societa'] ?? ''}'.trim();
  }

  @override
  void dispose() {
    if (Api.perCliente == _codice) {
      Api.perCliente = _primaCodice;
      Api.nomePerCliente = _primaNome;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// In cima a Nuova spedizione e Preventivo dello staff: per quale cliente si sta lavorando
class RigaSocietaStaff extends StatelessWidget {
  const RigaSocietaStaff({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Api.staff || Api.perCliente == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: InputDecorator(
        decoration: InputDecoration(
            labelText: TestiAdmin.t('societa'), isDense: true, prefixIcon: const Icon(Icons.business)),
        child: Text(Api.nomeProprio(Api.nomePerCliente ?? Api.perCliente!),
            style: TextStyle(fontWeight: FontWeight.w600, color: context.colori.testo)),
      ),
    );
  }
}
