import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../servizi/api.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/icona_ritiro.dart';
import 'dettaglio_spedizione.dart';
import 'entrata.dart';
import 'le_mie_spedizioni.dart';
import 'mio_profilo.dart';
import 'notifiche.dart';
import 'nuova_spedizione.dart';
import 'pagamenti_fatture.dart';
import 'ritiri.dart';
import 'preventivo.dart';
import '../widget/striscia_servizio.dart';
import '../widget/elimina_spedizione.dart';
import '../widget/menu_ospite.dart';

/// Pagina principale (nota 373 V3): saluto e codice cliente, quattro card (Nuova spedizione,
/// Preventivo veloce, Le mie spedizioni, Fatture e pagamenti), credito solo per i prepagati,
/// ultima spedizione, barra in basso. Il cerchio con le iniziali apre «Il mio profilo».
class SchermataProfilo extends StatefulWidget {
  const SchermataProfilo({super.key});

  @override
  State<SchermataProfilo> createState() => SchermataProfiloState();
}

class SchermataProfiloState extends State<SchermataProfilo> {
  Map<String, dynamic>? _io;
  Map<String, dynamic>? _credito;
  /// Nota 373 V18: le ultime 5 spedizioni, quante fatture ci sono e quante sono da pagare
  List<Map<String, dynamic>> _ultime = [];

  /// Nota 434 V4: testi del sito per eliminare e per la richiesta in corso, come nella lista
  Map<String, dynamic> _testiElim = {};
  int _fattureTotali = 0;
  int _fattureDaPagare = 0;
  double _totaleDaPagare = 0;
  String? _errore;
  bool _attesa = true;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      // Nota 434 V6: le letture partono tutte insieme; una che non riesce non ferma le altre
      // (solo la chiave non valida riporta all'entrata). Il credito senza i movimenti.
      Future<Map<String, dynamic>?> facoltativa(Future<Map<String, dynamic>> chiamata) async {
        try {
          return await chiamata;
        } on ErroreApi catch (e) {
          if (e.codice == 'chiave_non_valida') rethrow;
          return null;
        }
      }

      final letture = await Future.wait<Map<String, dynamic>?>([
        Api.io(),
        Api.credito(soloSaldo: true).then<Map<String, dynamic>?>((c) => c, onError: (_) => {'attivo': false}),
        facoltativa(Api.leMieSpedizioni()),
        facoltativa(Api.fatture(perPagina: 1)),
        facoltativa(Api.pagamentiAperti()),
      ]);
      final io = letture[0]!;
      final Map<String, dynamic>? credito = letture[1];
      var ultime = <Map<String, dynamic>>[];
      var testiElim = _testiElim;
      final r = letture[2];
      if (r != null) {
        testiElim = (r['testi_eliminazione'] as Map<String, dynamic>?) ?? testiElim;
        final righe = ((r['spedizioni'] as List?) ?? []).cast<Map<String, dynamic>>();
        // le bozze non sono spedizioni partite (nota 373 V8)
        ultime = righe.where((x) => !const {'bozza', 'da_completare'}.contains('${x['tipo']}')).take(5).toList();
      }
      // Nota 373 V22: le letture sono separate, una che non riesce non fa sparire la card Fatture
      var fattureTotali = _fattureTotali;
      var daPagare = _fattureDaPagare;
      var totaleDaPagare = _totaleDaPagare;
      if (letture[3] != null) fattureTotali = (letture[3]!['totale_fatture'] as num?)?.toInt() ?? 0;
      if (letture[4] != null) {
        final f = (letture[4]!['fatture'] as Map?) ?? {};
        daPagare = (f['quante'] as num?)?.toInt() ?? 0;
        totaleDaPagare = (f['totale'] as num?)?.toDouble() ?? 0;
      }
      if (!mounted) return;
      setState(() {
        _io = io;
        _credito = credito;
        _ultime = ultime;
        _testiElim = testiElim;
        _fattureTotali = fattureTotali;
        _fattureDaPagare = daPagare;
        _totaleDaPagare = totaleDaPagare;
      });
      // Notifiche sul telefono: permesso e registrazione (non blocca la schermata)
      Notifiche.attiva(Testi.di(context).lingua);
      // Una notifica toccata ad app chiusa apre ora il dettaglio della spedizione
      Notifiche.profiloPronto();
      Notifiche.aggiornaNumero();
    } on ErroreApi catch (e) {
      if (e.codice == 'chiave_non_valida') {
        await Api.esci();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SchermataEntrata()));
        return;
      }
      if (mounted) setState(() => _errore = Testi.di(context).errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// € prima dell'importo, separatore delle migliaia: € 1.000,00 (it, es, de) / € 1,000.00 (en) / € 1 000,00 (fr).
  static String euro(num valore, String lingua) {
    final parti = valore.abs().toStringAsFixed(2).split('.');
    final migliaia = lingua == 'en' ? ',' : lingua == 'fr' ? ' ' : '.';
    final decimali = lingua == 'en' ? '.' : ',';
    final intero = parti[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => migliaia);
    return '€ ${valore < 0 ? '-' : ''}$intero$decimali${parti[1]}';
  }

  Future<void> _apri(Widget schermata) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => schermata));
    // credito, ultima spedizione e nome possono essere cambiati
    if (mounted) _carica();
  }

  /// Regola di Luca (nota 373 V22): chi ha almeno una fattura, anche pagata, le vede tutte
  bool get _haFatture => _fattureTotali > 0 || _fattureDaPagare > 0;

  /// Nota 373 V18: la sezione mostra solo le schede che il cliente ha (fatture, credito)
  Widget _sezionePagamenti({int scheda = 0}) => SchermataPagamentiFatture(
      scheda: scheda, conFatture: _haFatture, conCredito: _credito?['attivo'] == true);

  String get _iniziali {
    final parole = '${_io?['nome_completo'] ?? ''}'.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parole.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      // Nota 434 V20: logo a sinistra, a destra campanella e sole/luna (proposta V10-V19);
      // il profilo e' nel menu in basso
      appBar: barraApp(context, azioni: [
        ValueListenableBuilder<int>(
          valueListenable: Notifiche.nonLette,
          builder: (context, numero, _) => IconButton(
            onPressed: _io == null ? null : () => _apri(const SchermataNotifiche()),
            icon: Badge(
              isLabelVisible: numero > 0,
              backgroundColor: Stile.rosso,
              textColor: Colors.white,
              label: Text(numero > 99 ? '99+' : '$numero'),
              child: Icon(Symbols.notifications, color: context.colori.testo, size: 26),
            ),
          ),
        ),
        // Nota 434 V22: in alto solo campanella e avatar (chiaro/scuro e' nel profilo)
        const SizedBox(width: 4),
        InkWell(
          customBorder: const CircleBorder(),
          onTap: _io == null ? null : () => _apri(const SchermataMioProfilo()),
          child: CircleAvatar(
            radius: 18,
            backgroundColor: Stile.verdePulsanti,
            child: Text(_iniziali, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ),
      ]),
      body: SafeArea(
        child: _attesa && _io == null
            ? const Center(child: CircularProgressIndicator())
            : _errore != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_errore!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        OutlinedButton(onPressed: _carica, child: Text(t.t('riprova'))),
                      ]),
                    ),
                  )
                : RefreshIndicator(onRefresh: _carica, child: _contenuto(t)),
      ),
      bottomNavigationBar: BarraInBasso(
        attiva: 0,
        apri: (schermata) => _apri(schermata),
        fatture: _sezionePagamenti,
        codiceCliente: '${_io?['codice'] ?? ''}',
      ),
    );
  }

  /// Nota 434 V20: altezza del riquadro blu (credito o fatture) e dei quattro pulsanti verdi,
  /// che sono alti esattamente quanto il riquadro (proposta V17)
  static const double _altezzaRiquadro = 96;
  static const double _spazio = 8;

  /// Riquadro blu in cima: credito prepagato, oppure (senza credito) fatture da pagare
  Widget _riquadroBlu({required String titolo, required String importo, required String sotto,
      required VoidCallback onTap}) {
    const bianco = TextStyle(color: Colors.white);
    final tenue = Colors.white.withValues(alpha: 0.85);
    return Material(
      color: Stile.blu,
      borderRadius: Stile.angoli,
      child: InkWell(
        borderRadius: Stile.angoli,
        onTap: onTap,
        child: SizedBox(
          height: _altezzaRiquadro,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(titolo, style: bianco.copyWith(fontSize: 13, color: tenue)),
                  Text(importo, style: bianco.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.1)),
                  Text(sotto, maxLines: 1, overflow: TextOverflow.ellipsis, style: bianco.copyWith(fontSize: 12, color: tenue)),
                ]),
          ),
        ),
      ),
    );
  }

  /// Uno dei quattro pulsanti verdi: icona bianca in alto, scritta in basso
  Widget _pulsanteVerde(Widget icona, String testo, VoidCallback onTap) => Material(
        color: Stile.verdePulsanti,
        borderRadius: Stile.angoli,
        child: InkWell(
          borderRadius: Stile.angoli,
          onTap: onTap,
          child: SizedBox(
            height: _altezzaRiquadro,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconTheme.merge(data: const IconThemeData(color: Colors.white, size: 26), child: icona),
                    Text(testo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.2)),
                  ]),
            ),
          ),
        ),
      );

  Widget _contenuto(Testi t) {
    final c = context.colori;
    final nome = '${_io?['nome_completo'] ?? ''}'.trim().split(RegExp(r'\s+')).first;
    final voci = [
      (const Icon(Symbols.package_2) as Widget, t.t('home_spedizione'), const SchermataNuovaSpedizione() as Widget),
      (const Icon(Symbols.calculate), t.t('home_preventivo'), const SchermataPreventivo() as Widget),
      // nota 434 V29: «Ritiri» apre l'elenco, con «Prenota un nuovo ritiro» in alto
      (const IconaRitiro(size: 26), t.t('ritiri'), const SchermataRitiri() as Widget),
      (const Icon(Symbols.list_alt), t.t('le_mie_spedizioni'), const SchermataLeMieSpedizioni() as Widget),
    ];
    final prepagato = _credito?['attivo'] == true;
    final codice = '${_io?['codice'] ?? ''}'.trim();
    // iPad: i quattro pulsanti su una riga
    final larga = MediaQuery.of(context).size.width >= 700;
    final pulsanti = [
      for (final (icona, testo, schermata) in voci) _pulsanteVerde(icona, testo, () => _apri(schermata)),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
      Text('${t.t('ciao')} $nome', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: c.testo)),
      const SizedBox(height: 2),
      Text('${t.t('codice_cliente')} ${codice.isEmpty ? '-' : codice}', style: TextStyle(color: Stile.grigio, fontSize: 14)),
      const SizedBox(height: 14),
      if (prepagato) ...[
        _riquadroBlu(
            titolo: t.t('saldo'),
            importo: euro((_credito?['saldo'] as num?) ?? 0, t.lingua),
            sotto: '${t.t('ricarica_credito')} · ${t.t('movimenti')}',
            onTap: () => _apri(_sezionePagamenti(scheda: 1))),
        const SizedBox(height: _spazio),
      ] else if (_haFatture) ...[
        _riquadroBlu(
            titolo: t.t('fatture_da_pagare_titolo'),
            importo: euro(_totaleDaPagare, t.lingua),
            sotto: _fattureDaPagare > 0
                ? '$_fattureDaPagare ${t.t('da_pagare').toLowerCase()} · ${t.t('paga')}'
                : t.t('fatture'),
            onTap: () => _apri(_sezionePagamenti())),
        const SizedBox(height: _spazio),
      ],
      if (larga)
        Row(children: [
          for (var i = 0; i < pulsanti.length; i++) ...[
            if (i > 0) const SizedBox(width: _spazio),
            Expanded(child: pulsanti[i]),
          ],
        ])
      else
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: _spazio),
          Row(children: [
            Expanded(child: pulsanti[r * 2]),
            const SizedBox(width: _spazio),
            Expanded(child: pulsanti[r * 2 + 1]),
          ]),
        ],
      if (_ultime.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text(t.t('ultime_spedizioni'),
            style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 8),
        for (final riga in _ultime)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _scorrevole(riga),
          ),
      ],
    ]);
  }

  /// Nota 434 V4: eliminare scorrendo anche dalla home, con le stesse regole e funzioni della lista
  Widget _scorrevole(Map<String, dynamic> riga) {
    final card = _UltimaSpedizione(riga: riga, apri: _apri,
        testoRichiesta: '${_testiElim['elim_richiesta_aperta'] ?? ''}');
    final azione = riga['da_pagare'] == true ? null : riga['elimina'] as String?;
    if (azione == null || riga['id'] is! int) return card;
    return Dismissible(
      key: ValueKey('home-${riga['tipo']}-${riga['id']}'),
      direction: DismissDirection.endToStart,
      background: sfondoElimina(context),
      confirmDismiss: (_) async {
        final esito = await eliminaSpedizione(context, riga['id'] as int, azione, _testiElim);
        if (esito == EsitoEliminazione.richiestaInviata && mounted) {
          // resta in elenco col riquadro rosso, e non scorre piu'
          setState(() {
            riga['elimina'] = null;
            riga['eliminazione_richiesta'] = true;
          });
        }
        return esito == EsitoEliminazione.eliminata;
      },
      onDismissed: (_) => setState(() => _ultime.remove(riga)),
      child: card,
    );
  }
}

/// Nota 373 V18: una delle ultime spedizioni. MOS e data, mittente e destinatario, servizio
/// con la sua striscia e lo stato; una freccina a destra, si apre toccando la card.
class _UltimaSpedizione extends StatelessWidget {
  const _UltimaSpedizione({required this.riga, required this.apri, this.testoRichiesta = ''});

  final Map<String, dynamic> riga;
  final Future<void> Function(Widget) apri;

  /// Nota 434 V4: testo del riquadro rosso «Eliminazione richiesta»
  final String testoRichiesta;

  static const _arancio = Color(0xFFFF9800);

  static Color _colore(String? esadecimale) {
    final testo = (esadecimale ?? '').replaceAll('#', '').trim();
    final valore = int.tryParse(testo, radix: 16);
    if (testo.length != 6 || valore == null) return Stile.grigio;
    return Color(0xFF000000 | valore);
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final c = context.colori;
    final id = riga['id'] as int?;
    final tipo = '${riga['tipo']}';
    final lavorazione = riga['da_pagare'] == true || tipo == 'richiesta';
    final colore = lavorazione ? _arancio : _colore(riga['colore'] as String?);
    final scuro = context.temaScuro ? colore : (Color.lerp(colore, Colors.black, 0.35) ?? colore);
    final stato = lavorazione ? t.t('in_lavorazione') : '${riga['stato'] ?? ''}'.trim();
    final servizio = '${riga['servizio'] ?? ''}'.trim();
    return CardApp(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      onTap: id == null ? null : () => apri(SchermataDettaglioSpedizione(id: id, vecchia: tipo == 'vecchia')),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: 'MOS ', style: TextStyle(color: c.grigioLeggero, fontWeight: FontWeight.w500)),
                      TextSpan(text: _mos(riga['mos'] ?? riga['id'])),
                    ]),
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: c.testo)),
              ),
              if (riga['data'] != null) Text('${riga['data']}', style: TextStyle(color: Stile.grigio, fontSize: 13)),
            ]),
            const SizedBox(height: 6),
            _lato(context, t.t('mittente'), riga['mittente'], riga['mitt_cap'], riga['mitt_citta'],
                riga['mitt_nazione'] ?? riga['mitt_codice_nazione']),
            _lato(context, t.t('destinatario'), riga['destinatario'], riga['dest_cap'], riga['dest_citta'],
                riga['dest_nazione'] ?? riga['dest_codice_nazione']),
            const SizedBox(height: 2),
            Row(children: [
              if (servizio.isNotEmpty) ...[
                StrisciaServizio(colore: StrisciaServizio.daTesto(riga['colore_servizio']), larghezza: 24, altezza: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(servizio,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.testo)),
                ),
              ] else
                const Spacer(),
              // lo stato sempre a destra (fino a mezza riga, poi va a capo)
              if (stato.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.42),
                  child: Text(stato,
                      maxLines: 2,
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scuro, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
            ]),
            // Nota 434 V4: richiesta di eliminazione in corso, come nella lista e nella scheda
            if (riga['eliminazione_richiesta'] == true) ...[
              const SizedBox(height: 6),
              RiquadroEliminazioneRichiesta(testo: testoRichiesta),
            ],
          ]),
        ),
        Icon(Icons.chevron_right, color: Stile.grigio),
      ]),
    );
  }

  Widget _lato(BuildContext context, String etichetta, dynamic nome, dynamic cap, dynamic citta, dynamic nazione) {
    String pulito(dynamic v) => Api.nomeProprio(v == null ? '' : '$v'.trim());
    final chi = pulito(nome);
    final luogo = [cap == null ? '' : '$cap'.trim(), pulito(citta)].where((v) => v.isNotEmpty).join(' ');
    final dove = [luogo, pulito(nazione)].where((v) => v.isNotEmpty).join(' · ');
    if (chi.isEmpty && dove.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 92, child: Text(etichetta, style: TextStyle(color: Stile.grigio, fontSize: 12))),
        Expanded(
          child: Text([chi, dove].where((v) => v.isNotEmpty).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: context.colori.testo)),
        ),
      ]),
    );
  }

  /// MOS a gruppi: 5557171 -> 555 7171
  static String _mos(dynamic v) {
    final s = '$v';
    return s.length == 7 ? '${s.substring(0, 3)} ${s.substring(3)}' : s;
  }
}

/// Riquadro con bordo sottile e angoli a 2 px, nei colori del tema.
class CardApp extends StatelessWidget {
  const CardApp({super.key, required this.child, this.onTap, this.bordo = true, this.padding = const EdgeInsets.all(16)});

  final bool bordo;

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colori;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
          borderRadius: Stile.angoli, side: bordo ? BorderSide(color: c.bordo) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Barra in basso (nota 434 V21): Home, Spedizioni, Nuova, Fatture, Contatti (la rubrica).
/// Il profilo si apre dall'avatar in alto, i ritiri da «Prenota ritiro».
class BarraInBasso extends StatelessWidget {
  const BarraInBasso(
      {super.key, required this.attiva, required this.apri, required this.fatture, this.codiceCliente = ''});

  /// Per togliere dalla rubrica la propria scheda
  final String codiceCliente;

  final int attiva;
  final void Function(Widget schermata) apri;

  /// La sezione fatture e credito, con le sole schede che il cliente ha
  final Widget Function() fatture;

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return BordoMenu(
      child: NavigationBar(
        selectedIndex: attiva,
        onDestinationSelected: (i) {
          if (i == attiva) return;
          switch (i) {
            case 1:
              apri(const SchermataLeMieSpedizioni());
            case 2:
              apri(const SchermataNuovaSpedizione());
            case 3:
              apri(fatture());
            case 4:
              apri(SchermataRubrica(codiceCliente: codiceCliente));
          }
        },
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t.t('home')),
          NavigationDestination(icon: const Icon(Symbols.list), label: t.t('spedizioni')),
          NavigationDestination(icon: const Icon(Symbols.add_circle), label: t.t('nav_nuova')),
          NavigationDestination(icon: const Icon(Symbols.credit_card), label: t.t('fatture')),
          NavigationDestination(icon: const Icon(Icons.people), label: t.t('contatti')),
        ],
      ),
    );
  }
}
