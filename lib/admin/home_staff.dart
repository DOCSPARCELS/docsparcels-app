import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../schermate/entrata.dart';
import '../schermate/profilo.dart' show ColoriHome;
import '../servizi/api.dart';
import '../stile.dart';
import 'barra_staff.dart';
import 'blocco_staff.dart';
import 'in_arrivo.dart';
import 'testi_admin.dart';

/// Nota 510 V3: home di admin e operatori. Stessa grafica della home dei clienti (testata blu,
/// pulsanti verdi in rilievo, tema chiaro e scuro). Le card le decide il gestionale
/// (/app/api/admin/permessi), come la barra del sito: si vede solo quello che si puo' usare.
class SchermataHomeStaff extends StatefulWidget {
  const SchermataHomeStaff({super.key});

  @override
  State<SchermataHomeStaff> createState() => _SchermataHomeStaffState();
}

class _SchermataHomeStaffState extends State<SchermataHomeStaff> {
  Map<String, dynamic>? _dati;
  Map<String, dynamic>? _daConfermare;
  bool _attesa = true;
  String? _errore;

  @override
  void initState() {
    super.initState();
    BloccoStaff.attiva();
    _carica();
  }

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final dati = await Api.adminPermessi();
      Map<String, dynamic>? conteggio;
      if ((dati['card'] as Map?)?['da_confermare'] == true) {
        try {
          conteggio = await Api.adminDaConfermare();
        } on ErroreApi catch (e) {
          if (e.codice == 'chiave_non_valida') rethrow;
        }
      }
      if (!mounted) return;
      setState(() {
        _dati = dati;
        _daConfermare = conteggio;
      });
    } on ErroreApi catch (e) {
      if (e.codice == 'chiave_non_valida' || e.codice == 'solo_staff') {
        // chiave scaduta (7 giorni senza uso) o utente non piu' dello staff: si rientra
        await _esci(conferma: false);
        return;
      }
      if (mounted) {
        setState(() => _errore = e.codice == 'rete' ? TestiAdmin.t('errore_rete') : TestiAdmin.t('errore_caricamento'));
      }
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  Future<void> _esci({bool conferma = true}) async {
    if (conferma) {
      final si = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          content: Text(TestiAdmin.t('esci_domanda'), textAlign: TextAlign.center),
          // Nota 510 V6: i due pulsanti in una riga, ognuno con la sua meta' (come nell'entrata):
          // da solo il pulsante verde del tema vorrebbe una larghezza infinita
          actions: [
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(TestiAdmin.t('annulla')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('esci')))),
            ]),
          ],
        ),
      );
      if (si != true) return;
    }
    BloccoStaff.disattiva();
    await Api.esci();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
  }

  Future<void> _apri(Widget schermata) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => schermata));
    if (mounted) _carica(); // il numero Da confermare puo' essere cambiato
  }

  void _inArrivo(String chiave) => _apri(SchermataInArrivo(titolo: TestiAdmin.t(chiave)));

  @override
  Widget build(BuildContext context) {
    final fondo = ColoriHome.fondo(context);
    return Scaffold(
      backgroundColor: fondo,
      body: SafeArea(
        child: _attesa && _dati == null
            ? const Center(child: CircularProgressIndicator())
            : _errore != null && _dati == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_errore!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: _carica, child: Text(TestiAdmin.t('riprova'))),
                        TextButton(onPressed: _esci, child: Text(TestiAdmin.t('esci'))),
                      ]),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _carica,
                    child: ListView(padding: EdgeInsets.zero, children: [_testata(), _card()]),
                  ),
      ),
    );
  }

  Widget _testata() {
    final scuro = context.temaScuro;
    final fondo = ColoriHome.fondo(context);
    final nome = '${_dati?['nome_completo'] ?? _dati?['nome_utente'] ?? ''}'.trim().split(RegExp(r'\s+')).first;
    final ruolo = '${_dati?['ruolo'] ?? ''}';
    return Stack(children: [
      Positioned.fill(
        child: LayoutBuilder(
          builder: (_, k) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Stile.blu, Stile.blu, fondo, fondo],
                stops: [0, ((scuro ? 125.8 : 165.0) / k.maxHeight).clamp(0.0, 1.0), 1, 1],
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 6, 24),
        child: Column(children: [
          Row(children: [
            Image.asset('assets/immagini/logo_scuro.png', height: 48, semanticLabel: "Doc's & Parcels"),
            const Spacer(),
            IconTheme.merge(data: const IconThemeData(color: Colors.white), child: const LenteTrova()),
            IconButton(
              tooltip: TestiAdmin.t('esci'),
              icon: const Icon(Symbols.logout, color: Colors.white),
              onPressed: _esci,
            ),
          ]),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${TestiAdmin.t('ciao')} $nome',
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
              Text(TestiAdmin.t(ruolo == 'admin' ? 'ruolo_admin' : 'ruolo_operatore'),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _card() {
    final card = ((_dati?['card'] as Map?) ?? {}).cast<String, dynamic>();
    bool si(String k) => card[k] == true;
    final pulsanti = <Widget>[
      if (si('spedizioni')) _pulsante(Symbols.local_shipping, 'spedizioni', () => _inArrivo('spedizioni')),
      if (si('nuova_spedizione')) _pulsante(Symbols.add_box, 'nuova_spedizione', () => _inArrivo('nuova_spedizione')),
      if (si('preventivo')) _pulsante(Symbols.calculate, 'preventivo', () => _inArrivo('preventivo')),
      if (si('contatti')) _pulsante(Symbols.contacts, 'contatti', () => _inArrivo('contatti')),
      if (si('fatture')) _pulsante(Symbols.receipt_long, 'fatture', () => _inArrivo('fatture')),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (si('da_confermare')) ...[_boxDaConfermare(), const SizedBox(height: 12)],
        // due pulsanti per riga, come nella home dei clienti
        for (var i = 0; i < pulsanti.length; i += 2) ...[
          Row(children: [
            Expanded(child: pulsanti[i]),
            const SizedBox(width: 12),
            Expanded(child: i + 1 < pulsanti.length ? pulsanti[i + 1] : const SizedBox.shrink()),
          ]),
          const SizedBox(height: 12),
        ],
        if (pulsanti.isEmpty && !si('da_confermare'))
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(TestiAdmin.t('nessuna_card'), textAlign: TextAlign.center),
          ),
      ]),
    );
  }

  /// Verde con luce in alto e ombra morbida sotto, come i pulsanti della home dei clienti
  static BoxDecoration _rilievo() => BoxDecoration(
        borderRadius: Stile.angoli,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(Stile.verdePulsanti, Colors.white, 0.14)!, Stile.verdePulsanti, Stile.verdePulsanti],
          stops: const [0, 0.45, 1],
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 6, offset: const Offset(0, 3))],
      );

  Widget _verdeInRilievo({required double altezza, required double lato, required VoidCallback onTap, required Widget child}) =>
      Container(
        height: altezza,
        decoration: _rilievo(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: Stile.angoli,
            onTap: onTap,
            child: Padding(padding: EdgeInsets.symmetric(horizontal: lato), child: child),
          ),
        ),
      );

  Widget _pulsante(IconData icona, String chiave, VoidCallback onTap) => _verdeInRilievo(
        altezza: 52,
        lato: 10,
        onTap: onTap,
        child: Row(children: [
          Icon(icona, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(TestiAdmin.t(chiave),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ]),
      );

  /// Da confermare: il numero delle cose in attesa ben in vista (richieste dal modulo + Incomplete)
  Widget _boxDaConfermare() {
    const bianco = TextStyle(color: Colors.white);
    final tenue = bianco.copyWith(fontSize: 12, color: Colors.white.withValues(alpha: 0.85));
    final totale = (_daConfermare?['totale'] as num?)?.toInt();
    final richieste = (_daConfermare?['richieste'] as num?)?.toInt() ?? 0;
    final incomplete = (_daConfermare?['incomplete'] as num?)?.toInt() ?? 0;
    return _verdeInRilievo(
      altezza: 76,
      lato: 14,
      onTap: () => _inArrivo('da_confermare'),
      child: Row(children: [
        const Icon(Symbols.pending_actions, color: Colors.white, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(TestiAdmin.t('da_confermare'), style: bianco.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
            if (totale != null)
              Text('$richieste ${TestiAdmin.t('richieste_modulo')} · $incomplete ${TestiAdmin.t('incomplete')}',
                  style: tenue),
          ]),
        ),
        // il numero grande, in un cerchio bianco
        Container(
          constraints: const BoxConstraints(minWidth: 44),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
          child: Text(totale == null ? '–' : '$totale',
              style: const TextStyle(color: Stile.verdePulsanti, fontSize: 20, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}
