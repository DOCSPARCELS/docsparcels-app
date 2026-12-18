import 'dart:async';

import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/codice_contatto.dart';
import 'barra_staff.dart';
import 'testi_admin.dart';

/// Nota 510 V8/V9: Nuova spedizione e Preventivo dello staff sono le schermate dei clienti.
/// Il primo campo e' la Societa': scelto il cliente, la schermata dei clienti lavora per conto
/// suo (Api.perCliente: anagrafica, rubrica, imballaggi e prezzi del cliente).
/// Con [cliente] gia' scelto (scheda del contatto) si apre subito la schermata.
class SchermataSceltaCliente extends StatefulWidget {
  const SchermataSceltaCliente(
      {super.key,
      required this.titolo,
      required this.poi,
      this.cliente,
      this.occasionale = false,
      this.soloScelta = false,
      this.verso});

  /// Nota 623: 'a' = «Spedisci a» il contatto, 'da' = «Ricevi da» il contatto (scheda del contatto)
  final String? verso;

  /// Nota 550: aperta dalla riga Società del preventivo per cambiare cliente: il cliente toccato
  /// torna a chi l'ha aperta (Navigator.pop) invece di aprire [poi]
  final bool soloScelta;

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

  /// Nota 550: 50 alla volta, i successivi scorrendo in fondo (stessa ricerca)
  int _pagina = 1;
  int _pagine = 1;
  int _totale = 0;
  bool _altriAttesa = false;
  int _giro = 0;

  @override
  void dispose() {
    _ritardo?.cancel();
    super.dispose();
  }

  void _cambiato(String v) {
    _testo = v.trim();
    _ritardo?.cancel();
    if (_testo.length < 2) {
      _giro++;
      setState(() {
        _trovati = [];
        _totale = 0;
        _pagine = 1;
      });
      return;
    }
    _ritardo = Timer(const Duration(milliseconds: 400), _cerca);
  }

  Future<void> _cerca() async {
    final testo = _testo;
    final giro = ++_giro;
    setState(() {
      _attesa = true;
      _altriAttesa = false;
    });
    try {
      final r = await Api.contattiStaff(testo);
      if (!mounted || giro != _giro) return;
      setState(() {
        _trovati = ((r['contatti'] as List?) ?? []).cast<Map<String, dynamic>>();
        _pagina = (r['pagina'] as int?) ?? 1;
        _pagine = (r['pagine'] as int?) ?? 1;
        _totale = (r['totale'] as int?) ?? _trovati.length;
      });
    } on ErroreApi catch (_) {
      if (mounted && giro == _giro) setState(() => _trovati = []);
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  /// Nota 550: i 50 successivi della stessa ricerca
  Future<void> _altri() async {
    if (_attesa || _altriAttesa || _pagina >= _pagine || _testo.length < 2) return;
    final giro = _giro;
    setState(() => _altriAttesa = true);
    try {
      final r = await Api.contattiStaff(_testo, pagina: _pagina + 1);
      if (!mounted || giro != _giro) return;
      final gia = _trovati.map((c) => c['id']).toSet();
      setState(() {
        _trovati = [
          ..._trovati,
          ...((r['contatti'] as List?) ?? []).cast<Map<String, dynamic>>().where((c) => !gia.contains(c['id'])),
        ];
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
        _totale = (r['totale'] as int?) ?? _totale;
      });
    } on ErroreApi catch (_) {
      // resta l'elenco gia' caricato: si riprova scorrendo
    } finally {
      if (mounted && giro == _giro) setState(() => _altriAttesa = false);
    }
  }

  void _scegli(Map<String, dynamic> c) => widget.soloScelta
      ? Navigator.of(context).pop(c)
      : Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => ConCliente(cliente: c, child: widget.poi())));

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    if (widget.cliente != null) return ConCliente(cliente: widget.cliente!, verso: widget.verso, child: widget.poi());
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
          // Nota 550: quanti se ne vedono su quanti ne ha trovati la ricerca
          if (!_attesa && _totale > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(TestiAdmin.xDiY(_trovati.length, _totale), style: TextStyle(color: Stile.grigio, fontSize: 12)),
              ),
            ),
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
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _altri();
                return false;
              },
              child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: _trovati.length + (_pagina < _pagine && _trovati.isNotEmpty ? 1 : 0),
              separatorBuilder: (_, __) => Divider(height: 1, color: context.colori.bordo),
              itemBuilder: (_, i) {
                if (i == _trovati.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                        child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
                  );
                }
                final c = _trovati[i];
                String v(String k) => '${c[k] ?? ''}'.trim();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  minVerticalPadding: 12,
                  title: NomeConCodice(
                      nome: Api.nomeProprio(v('societa_op')),
                      codice: v('codice'),
                      stile: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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
  const ConCliente({super.key, required this.cliente, required this.child, this.verso});

  final Map<String, dynamic> cliente;
  final String? verso;
  final Widget child;

  @override
  State<ConCliente> createState() => _ConClienteState();
}

class _ConClienteState extends State<ConCliente> {
  late String _codice = '${widget.cliente['codice'] ?? ''}';
  String? _primaCodice;
  String? _primaNome;
  String? _primaVerso;

  /// Nota 550: la schermata «per conto di» aperta adesso (per cambiare cliente dal preventivo)
  static _ConClienteState? _aperta;
  _ConClienteState? _primaAperta;

  @override
  void initState() {
    super.initState();
    _primaCodice = Api.perCliente;
    _primaNome = Api.nomePerCliente;
    _primaVerso = Api.versoPerCliente;
    _usa(widget.cliente);
    Api.versoPerCliente = widget.verso;
    _primaAperta = _aperta;
    _aperta = this;
  }

  void _usa(Map<String, dynamic> cliente) {
    _codice = '${cliente['codice'] ?? ''}';
    Api.perCliente = _codice;
    Api.nomePerCliente = '${cliente['societa_op'] ?? cliente['societa'] ?? ''}'.trim();
    // scelto un altro cliente dalla riga: non e' piu' il contatto della scheda
    Api.versoPerCliente = null;
  }

  @override
  void dispose() {
    if (_aperta == this) _aperta = (_primaAperta?.mounted ?? false) ? _primaAperta : null;
    if (Api.perCliente == _codice) {
      Api.perCliente = _primaCodice;
      Api.nomePerCliente = _primaNome;
      Api.versoPerCliente = _primaVerso;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// In cima a Nuova spedizione e Preventivo dello staff: per quale cliente si sta lavorando.
/// Nota 550: con [cambiato] (preventivo) la riga si tocca e si sceglie un altro cliente, anche se
/// il preventivo e' partito dalla scheda di un contatto.
class RigaSocietaStaff extends StatelessWidget {
  const RigaSocietaStaff({super.key, this.cambiato});

  final VoidCallback? cambiato;

  Future<void> _cambia(BuildContext context) async {
    final scelto = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(
        builder: (_) => SchermataSceltaCliente(
            titolo: TestiAdmin.t('societa'), occasionale: true, soloScelta: true, poi: () => const SizedBox())));
    final aperta = _ConClienteState._aperta;
    if (scelto == null || aperta == null) return;
    aperta._usa(scelto);
    cambiato?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!Api.staff || Api.perCliente == null) return const SizedBox.shrink();
    // Nota 623: dalla scheda del contatto «Spedisci a X» o «Ricevi da X», scritto chiaro
    final verso = Api.versoPerCliente;
    if (verso != null) {
      final nome = Api.nomeProprio(Api.nomePerCliente ?? Api.perCliente!);
      final riga = Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
            color: Stile.verde.withValues(alpha: 0.08),
            borderRadius: Stile.angoli,
            border: Border.all(color: Stile.verde.withValues(alpha: 0.4))),
        child: Row(children: [
          Icon(verso == 'a' ? Icons.north_east : Icons.south_west, color: Stile.verdeTesto, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${TestiAdmin.t(verso == 'a' ? 'spedisci_a' : 'ricevi_da')} '),
              TextSpan(text: nome, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]), style: TextStyle(fontSize: 15, color: context.colori.testo)),
          ),
          if (cambiato != null) Icon(Icons.edit, size: 18, color: Stile.grigio),
        ]),
      );
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: cambiato == null ? riga : InkWell(borderRadius: Stile.angoli, onTap: () => _cambia(context), child: riga),
      );
    }
    final campo = InputDecorator(
      decoration: InputDecoration(
          labelText: TestiAdmin.t('societa'),
          isDense: true,
          prefixIcon: const Icon(Icons.business),
          suffixIcon: cambiato == null ? null : Icon(Icons.edit, size: 18, color: Stile.grigio)),
      child: NomeConCodice(
          nome: Api.nomeProprio(Api.nomePerCliente ?? Api.perCliente!),
          codice: Api.perCliente!,
          stile: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: context.colori.testo)),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: cambiato == null
          ? campo
          : InkWell(borderRadius: Stile.angoli, onTap: () => _cambia(context), child: campo),
    );
  }
}
