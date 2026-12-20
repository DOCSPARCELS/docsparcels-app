import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../servizi/api.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart' show tornaInCima;
import '../widget/cornice.dart';
import '../widget/lettore_codice.dart';
import '../widget/icona_ritiro.dart';
import '../widget/ritiro_mancante.dart';
import 'dettaglio_spedizione.dart';
import 'entrata.dart';
import 'le_mie_spedizioni.dart';
import 'mio_profilo.dart';
import 'notifiche.dart';
import 'nuova_spedizione.dart';
import 'pagamenti_fatture.dart';
import 'ritiri.dart';
import 'traccia_pubblica.dart';
import 'prenota_ritiro.dart';
import 'preventivo.dart';
import '../widget/striscia_servizio.dart';
import '../widget/spedizioni_card.dart' show spedizioniPrimoCollo;
import '../widget/elimina_spedizione.dart';
import '../widget/menu_ospite.dart';
import '../admin/assistente.dart';
import '../admin/home_staff.dart';
import '../admin/notifiche_staff.dart';
import '../admin/testi_admin.dart';

/// Pagina principale (nota 434 V50 V33, home della V50 V32): testata sfumata con logo, telefono ed email,
/// saluto e codice cliente, campanella e tre lineette («Il mio profilo»); campo Traccia; i pulsanti
/// verdi (nota 641 V2: tre per riga); un solo box (credito per i prepagati, altrimenti le fatture da pagare); ultime spedizioni.
///
/// Nota 510 V9: con [staff] e' anche la home di admin e operatori, con gli stessi componenti: cambiano
/// il sottotitolo (il ruolo), i pulsanti e il box (Da confermare), secondo i permessi del gestionale.
/// Per i clienti non cambia niente.
class SchermataProfilo extends StatefulWidget {
  const SchermataProfilo({super.key, this.staff = false});

  final bool staff;

  @override
  State<SchermataProfilo> createState() => SchermataProfiloState();
}

class SchermataProfiloState extends State<SchermataProfilo> with RouteAware {
  Map<String, dynamic>? _io;
  Map<String, dynamic>? _credito;

  /// Nota 434 V50 V33: campo «Traccia una spedizione» della testata
  final _traccia = TextEditingController();
  /// Nota 373 V18: le ultime 5 spedizioni, quante fatture ci sono e quante sono da pagare
  List<Map<String, dynamic>> _ultime = [];

  /// Nota 434 V4: testi del sito per eliminare e per la richiesta in corso, come nella lista
  Map<String, dynamic> _testiElim = {};
  int _fattureTotali = 0;
  int _fattureDaPagare = 0;
  double _totaleDaPagare = 0;
  String? _errore;
  bool _attesa = true;

  /// Nota 510 V9: numeri del box Da confermare dello staff

  /// Card dello staff permesse dal gestionale (spedizioni, nuova_spedizione, contatti, fatture...)
  Map<String, dynamic> get _card => ((_io?['card'] as Map?) ?? {}).cast<String, dynamic>();

  /// Nota 623: il logo delle altre schermate riporta alla home in cima
  final _scorri = ScrollController();

  void _inCima() {
    if (_scorri.hasClients) _scorri.jumpTo(0);
  }

  @override
  void initState() {
    super.initState();
    tornaInCima.addListener(_inCima);
    if (widget.staff) HomeStaff.avvia();
    _carica();
    if (!widget.staff) _ritorno = AppLifecycleListener(onResume: _tornaInVista);
  }

  /// Nota 648: l'app lasciata aperta sulla home chiede di nuovo del ritiro quando torna davanti
  AppLifecycleListener? _ritorno;
  void _tornaInVista() {
    if (mounted && _io != null) RitiroMancante.controlla(context);
  }

  /// Nota 510 V9: la home dello staff legge permessi, numero Da confermare e ultime spedizioni
  Future<void> _caricaStaff() async {
    final dati = await HomeStaff.carica();
    if (!mounted) return;
    setState(() {
      _io = dati.permessi;
      _ultime = dati.ultime;
    });
    // Nota 510 V8: il telefono dello staff riceve gli avvisi delle richieste da confermare.
    // Nota 638: l'admin ha la campanella del gestionale, con le non lette
    Notifiche.attiva(Testi.di(context).lingua);
    Notifiche.profiloPronto();
    Notifiche.aggiornaNumero();
  }

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      if (widget.staff) {
        await _caricaStaff();
        return;
      }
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
      // Nota 648: spedizione generata senza ritiro (non blocca la home)
      RitiroMancante.controlla(context);
    } on ErroreApi catch (e) {
      if (widget.staff && (e.codice == 'chiave_non_valida' || e.codice == 'solo_staff')) {
        // chiave scaduta (7 giorni senza uso) o utente non piu' dello staff: si rientra
        if (mounted) await esciStaff(context, conferma: false);
        return;
      }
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

  /// Nota 540: uscita del cliente dalla home, con la stessa domanda del profilo («Il mio profilo»)
  Future<void> _esciCliente() async {
    final t = Testi.di(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(t.t('conferma_uscita'), textAlign: TextAlign.center),
        actions: [
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(c, false),
                child: Text(t.t('no')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(t.t('si')))),
          ]),
        ],
      ),
    );
    if (si != true || !mounted) return;
    await Api.esci();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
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

  // ------------------------------------------------ nota 434 V50 V33: home della V50 V32 (A3-C / A3-F)

  /// Mentre la home e' in vista telefono ed email stanno nella sua testata, non nella barra in cima
  void _inVista(bool si) => WidgetsBinding.instance.addPostFrameCallback((_) => CorniceApp.contattiNascosti.value = si);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rotta = ModalRoute.of(context);
    if (rotta is PageRoute) CorniceApp.osservatore.subscribe(this, rotta);
  }

  @override
  void didPush() => _inVista(true);

  @override
  void didPopNext() => _inVista(true);

  @override
  void didPushNext() => _inVista(false);

  @override
  void didPop() => _inVista(false);

  @override
  void dispose() {
    _ritorno?.dispose();
    CorniceApp.osservatore.unsubscribe(this);
    _inVista(false);
    _traccia.dispose();
    tornaInCima.removeListener(_inCima);
    _scorri.dispose();
    super.dispose();
  }

  /// Il campo «Traccia una spedizione» apre il tracciamento col numero scritto (come l'entrata)
  void _cercaTraccia() {
    if (widget.staff) {
      // Nota 510 V9: per lo staff il campo e' Trova (MOS, AWB, telefono o societa'), come la lente
      final testo = _traccia.text.trim();
      if (testo.isEmpty) return;
      FocusScope.of(context).unfocus();
      _apri(SchermataLeMieSpedizioni(modo: ModoElenco.trova, testo: testo));
      return;
    }
    final numero = _traccia.text.replaceAll(' ', '').trim();
    if (numero.isEmpty) return;
    FocusScope.of(context).unfocus();
    _apri(SchermataTracciaPubblica(numero: numero));
  }

  /// Numero letto con la fotocamera (QR col MOS o codice a barre del corriere), poi il tracciamento
  Future<void> _leggiCodice() async {
    final numero = await LettoreCodice.apri(context);
    if (numero == null || !mounted) return;
    _traccia.text = numero;
    _cercaTraccia();
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final tema = Theme.of(context);
    final fondo = ColoriHome.fondo(context);
    // fondo bianco (chiaro) o grigio nuovo (scuro), anche sotto il menu in basso
    return Theme(
      data: tema.copyWith(
        scaffoldBackgroundColor: fondo,
        navigationBarTheme: tema.navigationBarTheme.copyWith(backgroundColor: fondo),
      ),
      child: Scaffold(
        backgroundColor: fondo,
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
                  : RefreshIndicator(
                      onRefresh: _carica,
                      // cifre proporzionali, come nelle immagini della V32
                      child: DefaultTextStyle.merge(
                          style: const TextStyle(fontFeatures: [FontFeature.proportionalFigures()]),
                          child: _contenuto(t)),
                    ),
        ),
        bottomNavigationBar: BarraInBasso(
          attiva: 0,
          apri: (schermata) => _apri(schermata),
          fatture: _sezionePagamenti,
          codiceCliente: '${_io?['codice'] ?? ''}',
          cardStaff: widget.staff ? _card : null,
        ),
      ),
    );
  }

  static const _scrittaContatti = TextStyle(
      fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500, height: 1.2);

  /// Telefono o email in testata: solo testo, si toccano
  Widget _contatto(String testo, Uri indirizzo) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          try {
            await launchUrl(indirizzo);
          } catch (_) {}
        },
        child: Text(testo, style: _scrittaContatti),
      );

  /// Nota 641 V2: pulsanti e riquadro hanno la stessa altezza e lo stesso spazio attorno
  static const _altezza = 64.0;
  static const _spazio = 16.0;
  static const _angoli = BorderRadius.all(Radius.circular(4));

  /// Nota 641 V2: leggero rilievo. Ombra morbida sotto; nel tema chiaro anche una luce sottile in alto e
  /// il bordo piu' scuro in basso (nello scuro la luce sembrava un bordino chiaro)
  static BoxDecoration _rilievo(bool scuro) {
    const base = Stile.verdePulsanti;
    final luce = Color.lerp(base, Colors.white, 0.28)!;
    final ombra = Color.lerp(base, Colors.black, 0.22)!;
    const filo = 1.5 / _altezza;
    return BoxDecoration(
      borderRadius: _angoli,
      color: scuro ? base : null,
      gradient: scuro
          ? null
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [luce, base, base, ombra],
              stops: const [0, filo * 1.5, 1 - filo * 1.5, 1],
            ),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 6, offset: const Offset(0, 3))],
    );
  }

  Widget _verdeInRilievo({required double lato, required VoidCallback onTap, required Widget child}) => Container(
        height: _altezza,
        decoration: _rilievo(context.temaScuro),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: _angoli,
            onTap: onTap,
            // cifre proporzionali come nel resto della home (Material rimetterebbe quelle del tema)
            child: DefaultTextStyle.merge(
              style: const TextStyle(fontFeatures: [FontFeature.proportionalFigures()]),
              child: Padding(padding: EdgeInsets.symmetric(horizontal: lato), child: child),
            ),
          ),
        ),
      );

  /// Nota 650: scritta dei pulsanti e del riquadro Fatture/credito, stessa grandezza (era 16)
  static const _scrittaPulsanti = TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w400, color: Colors.white);

  /// Uno dei pulsanti verdi: icona sopra e scritta sotto, al centro (nota 641 V2). Sui telefoni stretti
  /// o con le scritte grandi del telefono si rimpicciolisce tutto insieme, senza tagliare le parole
  Widget _pulsanteVerde(Widget icona, String testo, VoidCallback onTap) => _verdeInRilievo(
        lato: 6,
        onTap: onTap,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              IconTheme.merge(data: const IconThemeData(color: Colors.white, size: 26), child: icona),
              const SizedBox(height: 2),
              Text(testo,
                  maxLines: 1,
                  style: _scrittaPulsanti),
            ]),
          ),
        ),
      );

  /// Il box sotto i pulsanti: credito per i prepagati, altrimenti le fatture da pagare. Mai tutti e due,
  /// nessun collegamento dentro: toccandolo si apre la scheda Credito o Fatture.
  /// Nota 650: tutto su una riga, «Fatture · 2 da pagare · € 186,40», senza icona e senza grassetto
  Widget? _box(Testi t) {
    if (widget.staff) return null; // nota 645: «Incomplete» e' uno dei pulsanti
    Widget box(List<String> parti, VoidCallback onTap) => _verdeInRilievo(
          lato: 14,
          onTap: onTap,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(parti.join(' · '), maxLines: 1, style: _scrittaPulsanti),
            ),
          ),
        );
    if (_credito?['attivo'] == true) {
      return box([t.t('credito'), euro((_credito?['saldo'] as num?) ?? 0, t.lingua)], () => _apri(_sezionePagamenti(scheda: 1)));
    }
    if (_haFatture) {
      return box(
          [t.t('fatture'), '$_fattureDaPagare ${t.t('da_pagare').toLowerCase()}', euro(_totaleDaPagare, t.lingua)],
          () => _apri(_sezionePagamenti()));
    }
    return null;
  }

  /// Campo Traccia: trasparente, solo il bordo verde sotto; lente, scritta e QR bianchi
  Widget _campoTraccia(Testi t) {
    final chiaro = Colors.white.withValues(alpha: 0.85);
    final scritta = Theme.of(context).textTheme.bodyMedium!.copyWith(
        color: chiaro, fontSize: 13.5, fontFeatures: const [FontFeature.proportionalFigures()]);
    const senzaBordo = InputBorder.none;
    return Container(
      height: 44,
      padding: const EdgeInsets.fromLTRB(15, 0, 12, 0),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ColoriHome.verde(context), width: 3))),
      child: Row(children: [
        Icon(Symbols.search, color: chiaro, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _traccia,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            onSubmitted: (_) => _cercaTraccia(),
            cursorColor: Colors.white,
            // stessa scritta delle altre della home (il campo userebbe quella piu' spaziata del tema)
            style: scritta.copyWith(color: Colors.white),
            decoration: InputDecoration(
              hintText: widget.staff ? TestiAdmin.t('trova_suggerimento') : t.t('traccia_spedizione'),
              hintStyle: scritta,
              filled: false,
              isCollapsed: true,
              border: senzaBordo,
              enabledBorder: senzaBordo,
              focusedBorder: senzaBordo,
            ),
          ),
        ),
        // fotocamera: legge il QR col MOS o il codice a barre del corriere
        Tooltip(
          message: t.t('inquadra_codice'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _leggiCodice,
            child: const Padding(padding: EdgeInsets.all(3), child: Icon(Symbols.qr_code_scanner, color: Colors.white, size: 22)),
          ),
        ),
      ]),
    );
  }

  /// Nota 638: la campanella c'e' per i clienti e per l'admin (quella del gestionale)
  bool get _conCampanella => !widget.staff || _io?['ruolo'] == 'admin';

  /// Testata: sfumatura unica dal blu allo sfondo, logo e contatti, saluto, Traccia, i pulsanti, il riquadro
  /// e il titolo [sotto] («Ultime spedizioni»). Nota 641 V2: nel chiaro il bianco arriva appena sotto il
  /// riquadro (lo staff: sotto la seconda riga), nello scuro la sfumatura continua fin dietro il titolo
  Widget _testata(Testi t, List<Widget> pulsanti, int perRiga, Widget? box, Widget? sotto) {
    final scuro = context.temaScuro;
    final fondo = ColoriHome.fondo(context);
    final nome = '${_io?['nome_completo'] ?? ''}'.trim().split(RegExp(r'\s+')).first;
    final codice = '${_io?['codice'] ?? ''}'.trim();
    final contenuto = Stack(children: [
      Positioned.fill(
        child: LayoutBuilder(
          builder: (_, k) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Stile.blu, Stile.blu, fondo],
                // blu pieno fino a 165 nel chiaro, 125,8 nello scuro, poi sfuma fino allo sfondo
                stops: [0, ((scuro ? 125.8 : 165.0) / k.maxHeight).clamp(0.0, 1.0), 1],
              ),
            ),
          ),
        ),
      ),
      Padding(
        // Nota 434 V50 V54: stessi margini laterali delle card delle ultime spedizioni (16)
        padding: const EdgeInsets.fromLTRB(_spazio, 6, _spazio, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: EdgeInsets.zero, // nota 434 V50 V54: logo e contatti allineati alle card
            child: Column(children: [
              Row(children: [
                Image.asset('assets/immagini/logo_scuro.png', height: 48, semanticLabel: "Doc's & Parcels"),
                const SizedBox(width: 8),
                // nota 650: sui telefoni stretti (iPhone SE, 320 punti) i contatti si rimpiccioliscono
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      _contatto(CorniceApp.telefono, Uri(scheme: 'tel', path: CorniceApp.telefono.replaceAll(' ', ''))),
                      const SizedBox(height: 6),
                      _contatto(CorniceApp.email, Uri(scheme: 'mailto', path: CorniceApp.email)),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${t.t('ciao')} $nome',
                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                    Text(
                        widget.staff
                            // Nota 510 V9: per lo staff il ruolo al posto del codice cliente
                            ? TestiAdmin.t(_io?['ruolo'] == 'admin' ? 'ruolo_admin' : 'ruolo_operatore')
                            : '${t.t('codice_cliente')} ${codice.isEmpty ? '-' : codice}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
                  ]),
                ),
                if (_conCampanella) ValueListenableBuilder<int>(
                  valueListenable: Notifiche.nonLette,
                  builder: (context, numero, _) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _io == null
                        ? null
                        : () => _apri(widget.staff ? const SchermataNotificheStaff() : const SchermataNotifiche()),
                    child: Badge(
                      isLabelVisible: numero > 0,
                      backgroundColor: Stile.rosso,
                      textColor: Colors.white,
                      label: Text(numero > 99 ? '99+' : '$numero'),
                      // nota 650: solo il contorno giallo, vuota dentro
                      child: const Icon(Symbols.notifications, color: Color(0xFFFFDC5D), fill: 0, size: 26),
                    ),
                  ),
                ),
                if (_conCampanella) const SizedBox(width: 24),
                // Nota 641: l'Assistente, per chi ha l'interruttore «Vocale» acceso nella sezione Utenti
                if (widget.staff && HomeStaff.assistente) ...[
                  IconaAssistente(onTap: () => _apri(const SchermataAssistente())),
                  const SizedBox(width: 20),
                ],
                // Nota 540: freccia di uscita anche nella home, con la conferma come nel profilo
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _io == null ? null : (widget.staff ? () => esciStaff(context) : _esciCliente),
                  child: Tooltip(
                    message: widget.staff ? TestiAdmin.t('esci') : t.t('esci'),
                    child: const Icon(Symbols.logout, color: Colors.white, size: 26),
                  ),
                ),
                const SizedBox(width: 24), // nota 434 V50 V54: piu' spazio fra campanella e menu (era 16)
                // tre lineette: aprono quello che apriva l'avatar (Il mio profilo)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // Nota 510 V9: per lo staff le lineette aprono tema ed Esci
                  onTap: _io == null
                      ? null
                      : widget.staff
                          ? () => menuStaff(context)
                          : () => _apri(const SchermataMioProfilo()),
                  child: const Icon(Symbols.menu, color: Stile.verde, size: 28), // nota 434 V50 V35: lineette verdi
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          _campoTraccia(t),
          for (var r = 0; r < pulsanti.length; r += perRiga) ...[
            // nota 650: la prima riga un po' piu' staccata dalla riga verde di Traccia
            SizedBox(height: r == 0 ? _spazio + 4 : _spazio),
            Row(children: [
              for (var i = r; i < r + perRiga; i++) ...[
                if (i > r) const SizedBox(width: _spazio),
                // i posti senza permesso restano vuoti
                Expanded(child: i < pulsanti.length ? pulsanti[i] : const SizedBox.shrink()),
              ],
            ]),
          ],
          if (box != null) ...[const SizedBox(height: _spazio), box],
          if (scuro && sotto != null) sotto,
        ]),
      ),
    ]);
    if (scuro || sotto == null) return contenuto;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      contenuto,
      Padding(padding: const EdgeInsets.symmetric(horizontal: _spazio), child: sotto),
    ]);
  }

  Widget _contenuto(Testi t) {
    // Nota 510 V9: i pulsanti dello staff, secondo i permessi del gestionale
    final voci = widget.staff ? HomeStaff.voci(_card) : [
      (const Icon(Symbols.package_2) as Widget, t.t('home_spedisci'), const SchermataNuovaSpedizione() as Widget),
      (const Icon(Symbols.calculate), t.t('home_calcola'), const SchermataPreventivo() as Widget),
      // Nota 641 V2: «Ritiro» prenota subito; l'elenco dei ritiri sta nel menu in basso, come le spedizioni
      (const IconaRitiro(size: 26), t.t('ritiro'), const SchermataPrenotaRitiro() as Widget),
    ];
    final pulsanti = [for (final (icona, testo, schermata) in voci) _pulsanteVerde(icona, testo, () => _apri(schermata))];
    // iPad: i pulsanti dello staff su una riga sola
    final larga = MediaQuery.of(context).size.width >= 700;
    final titolo = _ultime.isEmpty
        ? null
        : Padding(
            // nota 641 V2: piu' vicino ai pulsanti (era 32)
            padding: EdgeInsets.only(top: context.temaScuro ? 20 : 8),
            child: Text(t.t('ultime_spedizioni'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ColoriHome.verde(context))),
          );
    return ListView(controller: _scorri, padding: EdgeInsets.zero, children: [
      _testata(t, pulsanti, larga && pulsanti.length > 3 ? pulsanti.length : 3, _box(t), titolo),
      if (_ultime.isNotEmpty)
        Padding(
          padding: EdgeInsets.fromLTRB(_spazio, context.temaScuro ? 0 : 12, _spazio, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // nota 434 V50 V47 V4: fra le card lo stesso spazio della lista «Le mie spedizioni» (era 12)
            for (final riga in _ultime) Padding(padding: const EdgeInsets.only(bottom: 32), child: _scorrevole(riga)),
          ]),
        ),
    ]);
  }

  /// Nota 434 V4: eliminare scorrendo anche dalla home, con le stesse regole e funzioni della lista
  Widget _scorrevole(Map<String, dynamic> riga) {
    final card = _UltimaSpedizione(riga: riga, apri: _apri,
        statoEliminazione: statoRichiestaEliminazione(Testi.di(context), _testiElim));
    final azione = riga['da_pagare'] == true ? null : riga['elimina'] as String?;
    if (azione == null || riga['id'] is! int) return card;
    return Dismissible(
      key: ValueKey('home-${riga['tipo']}-${riga['id']}'),
      direction: DismissDirection.endToStart,
      background: sfondoElimina(context),
      confirmDismiss: (_) async {
        final esito = await eliminaSpedizione(context, riga['id'] as int, azione, _testiElim);
        if (esito == EsitoEliminazione.richiestaInviata && mounted) {
          // resta in elenco con lo stato «Richiesta eliminazione» (nota 652), e non scorre piu'
          setState(() => segnaRichiestaEliminazione(riga));
        }
        return esito == EsitoEliminazione.eliminata;
      },
      onDismissed: (_) => setState(() => _ultime.remove(riga)),
      child: card,
    );
  }
}

/// Nota 434 V50 V33: colori della home della V50 V32. Nel tema scuro il grigio nuovo.
class ColoriHome {
  static const grigio = Color(0xFF4A4E55);
  static const grigioCard = Color(0xFF555A62);
  static const grigioRiga = Color(0xFF666B74);

  static Color fondo(BuildContext c) => c.temaScuro ? grigio : Colors.white;
  static Color superficie(BuildContext c) => c.temaScuro ? grigioCard : Colors.white;
  static Color riga(BuildContext c) => c.temaScuro ? grigioRiga : const Color(0xFFE3E5E8);
  static Color testo(BuildContext c) => c.temaScuro ? Colors.white : Stile.blu;
  static Color tenue(BuildContext c) => c.temaScuro ? const Color(0xFFD0D3D8) : const Color(0xFF6B6F78);
  static Color blu(BuildContext c) => c.temaScuro ? const Color(0xFF9FA8DA) : Stile.blu;
  static Color verde(BuildContext c) => c.temaScuro ? Stile.verde : Stile.verdePulsanti;
}

/// Nota 434 V50 V33: una delle ultime spedizioni, come nella V50 V32. In alto data a sinistra,
/// MOS a gruppi al centro (senza la parola «MOS»), stato a destra solo scritto; sotto Da, A e Servizio.
/// Si apre toccando la card.
class _UltimaSpedizione extends StatelessWidget {
  const _UltimaSpedizione({required this.riga, required this.apri, this.statoEliminazione = ''});

  final Map<String, dynamic> riga;
  final Future<void> Function(Widget) apri;

  /// Nota 652: scritta dello stato «Richiesta eliminazione»
  final String statoEliminazione;

  static const _arancio = Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final scuro = context.temaScuro;
    final testo = ColoriHome.testo(context);
    final tenue = ColoriHome.tenue(context);
    final id = riga['id'] as int?;
    final tipo = '${riga['tipo']}';
    final lavorazione = riga['da_pagare'] == true || tipo == 'richiesta';
    // Nota 652: stessi stati del sito, «Richiesta eliminazione» e «In richiesta»; da pagare resta «In lavorazione»
    final eliminazione = riga['eliminazione_richiesta'] == true;
    final stato = eliminazione
        ? statoEliminazione
        : lavorazione
            ? t.t(tipo == 'richiesta' ? 'in_richiesta' : 'in_lavorazione')
            : '${riga['stato'] ?? ''}'.trim();
    // Nota 434 V50 V35: lo stato ha il colore del codice di tracking del gestionale (lo manda il server);
    // senza colore restano il verde (consegnata) e il blu di prima
    final daServer = _coloreServer(riga['colore']);
    final coloreStato = eliminazione || lavorazione
        ? _arancio
        : daServer ??
            (riga['consegnata'] == true ? ColoriHome.verde(context) : ColoriHome.blu(context));
    final servizio = '${riga['servizio'] ?? ''}'.trim();
    final vettore = '${riga['vettore'] ?? ''}'.trim();
    final grezzo = vettore.isNotEmpty ? vettore : (servizio.isEmpty ? '' : servizio.split(' ').last);
    // mai tutto maiuscolo: le sigle corte (DHL, UPS, SDA, BRT) restano, FEDEX -> FedEx, il resto con le maiuscole giuste
    final corriere = grezzo.toLowerCase() == 'fedex'
        ? 'FedEx'
        : grezzo.length <= 3
            ? grezzo.toUpperCase()
            : Api.nomeProprio(grezzo);
    // Nota 434 V50 V53: sotto «Da» e «A» due righe, nome (o societa') sopra e citta' sotto,
    // ognuna con i puntini se e' troppo lunga
    List<String> chiDove(dynamic nome, dynamic citta) {
      String pulito(dynamic v) => Api.nomeProprio(v == null ? '' : '$v'.trim());
      return [pulito(nome), pulito(citta)].where((v) => v.isNotEmpty).toList();
    }

    Widget colonna(String etichetta, List<String> righe) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(etichetta, style: TextStyle(fontSize: 10.5, color: tenue)),
          for (final r in righe)
            Text(r, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: testo)),
        ]);

    return Container(
      decoration: BoxDecoration(
          color: ColoriHome.superficie(context),
          borderRadius: Stile.angoli,
          border: Border.all(color: ColoriHome.riga(context))),
      child: Material(
        type: MaterialType.transparency,
        // cifre proporzionali come nel resto della home (Material rimetterebbe quelle del tema)
        textStyle: DefaultTextStyle.of(context).style,
        child: InkWell(
          onTap: id == null ? null : () => apri(SchermataDettaglioSpedizione(id: id, vecchia: tipo == 'vecchia')),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                  color: ColoriHome.blu(context).withValues(alpha: scuro ? 0.16 : 0.06),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(2))),
              child: Row(children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('${riga['data'] ?? ''}',
                        style: TextStyle(fontSize: 13.5, color: tenue, fontWeight: FontWeight.w500)),
                  ),
                ),
                Text(_mos(riga['mos'] ?? riga['id']),
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: testo)),
                // Nota 434 V50 V40 V2: lo stato non sta piu' qui, va in fondo alla card
                const Expanded(child: SizedBox.shrink()),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: colonna(t.t('home_da'), chiDove(riga['mittente'], riga['mitt_citta']))),
                Expanded(child: colonna(t.t('home_a'), chiDove(riga['destinatario'], riga['dest_citta']))),
                if (corriere.isNotEmpty)
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(t.t('servizio'), style: TextStyle(fontSize: 10.5, color: tenue)),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                          width: 10,
                          height: 7,
                          decoration: BoxDecoration(
                              color: StrisciaServizio.daTesto(riga['colore_servizio']), borderRadius: Stile.angoli)),
                      const SizedBox(width: 4),
                      Text(corriere, style: TextStyle(fontSize: 12, color: testo)),
                    ]),
                  ]),
              ]),
            ),
            // Nota 510 V26: il primo collo (imballaggio, peso, misure), * se ce ne sono altri
            if (spedizioniPrimoCollo(riga, t.lingua) != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                child: Text(spedizioniPrimoCollo(riga, t.lingua)!, style: TextStyle(fontSize: 12, color: testo)), // nota 641 V2
              ),
            // Nota 434 V50 V40 V2: stato in fondo, su tutta la larghezza (V47 V4: senza la riga sopra),
            // centrato e in grassetto nel colore del codice di tracciamento del gestionale
            if (stato.isNotEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Text(stato,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: coloreStato)),
              ),
          ]),
        ),
      ),
    );
  }

  static Color? _coloreServer(dynamic esadecimale) {
    final testo = '${esadecimale ?? ''}'.replaceAll('#', '').trim();
    final valore = int.tryParse(testo, radix: 16);
    if (testo.length != 6 || valore == null) return null;
    return Color(0xFF000000 | valore);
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

/// Barra in basso (nota 434 V21, 641 V2): Home, Spedizioni, Ritiri, Contatti (la rubrica), Fatture.
/// Il profilo si apre dalle tre lineette in alto.
class BarraInBasso extends StatelessWidget {
  const BarraInBasso(
      {super.key, required this.attiva, required this.apri, required this.fatture, this.codiceCliente = '', this.cardStaff});

  /// Per togliere dalla rubrica la propria scheda
  final String codiceCliente;

  final int attiva;
  final void Function(Widget schermata) apri;

  /// La sezione fatture e credito, con le sole schede che il cliente ha
  final Widget Function() fatture;

  /// Nota 510 V9: card permesse allo staff (stessa barra; Fatture solo con il permesso). null = cliente
  final Map<String, dynamic>? cardStaff;

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final staff = cardStaff;
    // (voce, schermata da aprire): per il cliente le cinque di sempre
    final voci = <(NavigationDestination, Widget Function()?)>[
      (
        NavigationDestination(
            icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t.t('home')),
        null
      ),
      if (staff == null || staff['spedizioni'] == true)
        (
          NavigationDestination(icon: const Icon(Symbols.list), label: t.t('spedizioni')),
          staff == null ? () => const SchermataLeMieSpedizioni() : () => const SchermataLeMieSpedizioni(modo: ModoElenco.spedizioni)
        ),
      // Nota 641 V2: «Ritiri» al posto di «Nuova», Fatture per ultima
      if (staff == null || staff['ritiri'] == true)
        (
          NavigationDestination(icon: const IconaRitiro(size: 26), label: t.t('ritiri')),
          staff == null ? () => const SchermataRitiri() : () => HomeStaff.ritiri()
        ),
      if (staff == null || staff['contatti'] == true)
        (
          NavigationDestination(icon: const Icon(Icons.people), label: t.t('contatti')),
          staff == null ? () => SchermataRubrica(codiceCliente: codiceCliente) : () => HomeStaff.contatti()
        ),
      if (staff == null || staff['fatture'] == true)
        (
          NavigationDestination(icon: const Icon(Symbols.credit_card), label: t.t('fatture')),
          staff == null ? fatture : () => HomeStaff.fatture()
        ),
    ];
    // la barra vuole almeno due voci: finche' i permessi non sono letti resta solo il posto
    if (voci.length < 2) return const SizedBox(height: 80);
    return BordoMenu(
      child: NavigationBar(
        selectedIndex: attiva,
        onDestinationSelected: (i) {
          if (i == attiva) return;
          final schermata = voci[i].$2;
          if (schermata != null) apri(schermata());
        },
        destinations: [for (final v in voci) v.$1],
      ),
    );
  }
}
