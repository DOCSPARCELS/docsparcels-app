import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';

import 'dart:async';

import '../admin/barra_staff.dart';
import '../admin/pagamento_staff.dart';
import '../admin/testi_admin.dart';
import '../servizi/api.dart';
import '../stile.dart';
import '../widget/un_tocco.dart';
import '../widget/barra.dart';
import '../widget/fatture_card.dart';
import '../widget/pulsanti.dart';
import '../testi.dart';
import '../widget/riquadro_bonifico.dart';
import 'dettaglio_spedizione.dart';
import 'entrata.dart';
import 'pagamento_carta.dart';
import 'profilo.dart';

/// Pagamenti e fatture del cliente (nota 369): da pagare, fatture, credito prepagato.
/// Si paga come sul sito: carta nella pagina myPOS dentro l'app, bonifico con IBAN e
/// causale da copiare, credito per le fatture se basta.
class SchermataPagamentiFatture extends StatefulWidget {
  const SchermataPagamentiFatture({super.key, this.scheda = 0, this.conFatture = true, this.conCredito = true});

  /// 0 = Fatture, 1 = Credito (dalla card «Credito disponibile» della home, nota 373 V8)
  final int scheda;

  /// Nota 373 V18: solo le schede che il cliente ha (fatture, credito prepagato)
  final bool conFatture;
  final bool conCredito;

  @override
  State<SchermataPagamentiFatture> createState() => _SchermataPagamentiFattureState();
}

const _arancio = Color(0xFFFF9800);

String _euro(num? v, Testi t) => SchermataProfiloState.euro(v ?? 0, t.lingua);

String _data(dynamic v) => v == null ? '' : Api.dataBreve('$v');

/// Scelta del metodo, chiamata al server e seguito: carta (myPOS), bonifico (riquadro), credito.
/// Ritorna true se qualcosa e' cambiato e la schermata va riletta.
/// Nota 434 V6: con [soloSeRiuscito] la carta annullata o rifiutata ritorna false, cosi' chi
/// chiama non mostra un messaggio di riuscita (es. la ricarica del credito).
Future<bool> pagaCon(BuildContext context, List<String> metodi,
    Future<Map<String, dynamic>> Function(String metodo) chiamata, {bool soloSeRiuscito = false}) async {
  final t = Testi.di(context);
  final icone = {'credito': Icons.account_balance_wallet_outlined, 'carta': Icons.credit_card, 'bonifico': Icons.account_balance};
  final metodo = metodi.length == 1
      ? metodi.first
      : await showModalBottomSheet<String>(
          context: context,
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          builder: (c) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                child: Text(t.t('come_paghi'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
              ),
              for (final m in metodi)
                ListTile(
                  leading: Icon(icone[m], color: Stile.verde),
                  title: Text(t.t('metodo_$m')),
                  onTap: () => Navigator.pop(c, m),
                ),
              const SizedBox(height: 8),
            ]),
          ),
        );
  if (metodo == null || !context.mounted) return false;
  try {
    final r = await chiamata(metodo);
    if (!context.mounted) return true;
    if (r['metodo'] == 'carta' || metodo == 'carta') {
      final url = r['url'];
      if (url == null) throw ErroreApi('generico');
      final esito = await SchermataPagamentoCarta.apri(context, '$url');
      if (!context.mounted) return true;
      await _messaggio(context, t.t(esito == EsitoCarta.riuscito
          ? 'pagamento_ok'
          : esito == EsitoCarta.nonRiuscito
              ? 'pagamento_non_riuscito'
              : 'pagamento_non_completato'), riuscito: esito == EsitoCarta.riuscito);
      if (soloSeRiuscito && esito != EsitoCarta.riuscito) return false;
    } else if (metodo == 'bonifico') {
      await RiquadroBonifico.mostra(context, r, titolo: t.t('paga_con_bonifico'));
    } else {
      await _messaggio(context, t.t('pagato_col_credito'), riuscito: true);
    }
    return true;
  } on ErroreApi catch (e) {
    if (context.mounted) await _messaggio(context, e.messaggio ?? t.errore(e.codice), riuscito: false);
    return false;
  }
}

Future<void> _messaggio(BuildContext context, String testo, {required bool riuscito}) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        icon: Icon(riuscito ? Icons.check_circle : Icons.info_outline,
            color: riuscito ? Stile.verde : Stile.grigio, size: 48),
        content: Text(testo, textAlign: TextAlign.center),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(c), child: Text(Testi.di(context).t('ok')))],
      ),
    );

Future<void> _uscitaSeChiaveScaduta(BuildContext context, ErroreApi e) async {
  if (e.codice != 'chiave_non_valida') return;
  await Api.esci();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
}

/// Scarica e apre il PDF di una fattura ([indirizzo] = campo 'pdf' del server)
Future<void> apriPdfFattura(BuildContext context, String indirizzo, String numero) async {
  final t = Testi.di(context);
  void avviso(String testo) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo, textAlign: TextAlign.center)));
  try {
    final byte = await Api.scarica(indirizzo);
    // Se la fattura non e' del cliente il sito rimanda all'elenco: arriva una pagina, non un PDF
    if (byte.length < 4 || String.fromCharCodes(byte.take(4)) != '%PDF') throw ErroreApi('documento_non_disponibile');
    final cartella = await getTemporaryDirectory();
    final file = File('${cartella.path}/Fattura_${numero.replaceAll(RegExp(r'[^\w]+'), '_')}.pdf');
    await file.writeAsBytes(byte, flush: true);
    final esito = await OpenFilex.open(file.path);
    if (esito.type != ResultType.done && context.mounted) avviso(t.t('documento_non_apribile'));
  } on ErroreApi {
    if (context.mounted) avviso(t.t('documento_non_disponibile'));
  } catch (_) {
    if (context.mounted) avviso(t.t('documento_non_apribile'));
  }
}

/// Nota 434 V50 V35: «Pagata» verde, «Da pagare» (e «Scaduta») arancione dalla V50 V52; la nota di credito resta arancione
Color _coloreFattura(BuildContext context, Map<String, dynamic> f) => f['stato'] == 'pagata'
    ? ColoriCard.verde(context)
    : (f['nota_credito'] == true ? _arancio : ColoriCard.daPagare(context));

/// Da pagare: importo in rosso
bool _daPagare(Map<String, dynamic> f) => f['nota_credito'] != true && f['stato'] != 'pagata';

/// Nota 434 V50 V36 V2: niente «FT», si scrive «Fattura 412»; la nota di credito resta come arriva («NC 20»)
String _numeroFattura(Map<String, dynamic> f, Testi t) {
  final numero = Api.numeroFattura(f['numero']);
  return f['nota_credito'] == true || numero.startsWith('NC') ? numero : '${t.t('fattura')} $numero';
}

/// Nota 460: «1 spedizione» / «103 spedizioni»; vuoto se la fattura non ha spedizioni (es. una ricarica)
String _numeroSpedizioni(Map<String, dynamic> f, Testi t) {
  final n = (f['numero_spedizioni'] as num?)?.toInt() ?? 0;
  return n <= 0 ? '' : (n == 1 ? t.t('una_spedizione') : t.t('n_spedizioni').replaceAll('{n}', '$n'));
}

String _statoFattura(Map<String, dynamic> f, Testi t) => f['nota_credito'] == true
    ? t.t('nota_credito')
    : f['stato'] == 'pagata'
        ? t.t('fattura_pagata')
        : (f['scaduta'] == true ? t.t('fattura_scaduta') : t.t('fattura_da_pagare'));

class _SchermataPagamentiFattureState extends State<SchermataPagamentiFatture> with SingleTickerProviderStateMixin {
  // Nota 373 V5: niente piu' scheda «Da pagare»; le spedizioni da pagare stanno nelle Bozze
  /// Nota 373 V18: le schede presenti, in ordine ('fatture', 'credito')
  late final List<String> _nomi = [
    if (widget.conFatture || !widget.conCredito) 'fatture',
    if (widget.conCredito) 'credito',
  ];
  late final int _iniziale = _nomi.indexOf(widget.scheda == 1 ? 'credito' : 'fatture').clamp(0, _nomi.length - 1);
  late final TabController _schede = TabController(length: _nomi.length, vsync: this, initialIndex: _iniziale);
  final _chiaveFatture = GlobalKey<_FattureState>();
  final _chiaveCredito = GlobalKey<_CreditoState>();

  /// Schede viste prima: la freccia indietro ci torna, dalla prima si esce
  final List<int> _storia = [];
  late int _ultima = _iniziale;

  @override
  void initState() {
    super.initState();
    _schede.addListener(() {
      if (_schede.indexIsChanging || _schede.index == _ultima) return;
      _storia.add(_ultima);
      _ultima = _schede.index;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _schede.dispose();
    super.dispose();
  }

  /// Dopo un pagamento le schede si rileggono
  void _rileggiTutto() {
    _chiaveFatture.currentState?.ricarica();
    _chiaveCredito.currentState?.carica();
  }

  void _indietro() {
    final precedente = _storia.removeLast();
    _ultima = precedente;
    _schede.animateTo(precedente);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return PopScope(
      canPop: _storia.isEmpty,
      onPopInvokedWithResult: (uscito, _) {
        if (!uscito && _storia.isNotEmpty) _indietro();
      },
      child: Scaffold(
        appBar: barraApp(
          context,
          // il titolo segue la scheda aperta (nota 373 V8)
          // Nota 510 V8: per lo staff «Fatture», con la lente di Trova
          titolo: _nomi[_schede.index] == 'credito'
              ? t.t('credito')
              : (Api.staff ? TestiAdmin.t('fatture') : t.t('pagamenti_fatture')),
          azioni: Api.staff ? const [LenteTrova()] : null,
          // con una scheda sola niente barra delle schede
          sotto: _nomi.length < 2
              ? null
              : TabBar(
                  controller: _schede,
                  indicatorColor: Stile.verde,
                  labelColor: Stile.verde,
                  unselectedLabelColor: Stile.grigio,
                  tabs: [for (final n in _nomi) Tab(text: t.t(n))],
                ),
        ),
        body: SafeArea(
          child: TabBarView(controller: _schede, children: [
            for (final n in _nomi)
              n == 'fatture'
                  ? _Fatture(key: _chiaveFatture, cambiato: _rileggiTutto)
                  : _Credito(key: _chiaveCredito, cambiato: _rileggiTutto),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- fatture

class _Fatture extends StatefulWidget {
  const _Fatture({super.key, required this.cambiato});

  final VoidCallback cambiato;

  @override
  State<_Fatture> createState() => _FattureState();
}

class _FattureState extends State<_Fatture> with AutomaticKeepAliveClientMixin {
  static const _filtri = ['', 'da_pagare', 'pagate'];
  String _filtro = '';
  final List<Map<String, dynamic>> _righe = [];
  int _pagina = 0;
  int _pagine = 1;
  bool _attesa = false;
  String? _errore;
  int _giro = 0;

  /// Nota 373 V5: fatture scelte per pagarle insieme (prima nella scheda «Da pagare»)
  final Set<int> _scelte = {};
  Map<String, dynamic> _credito = {};
  dynamic _pdfAperto;

  /// Nota 510 V8, staff: ricerca per cliente o numero (sul server) e azioni permesse
  String _cerca = '';
  Timer? _ritardo;
  Map<String, dynamic> _azioni = {};

  @override
  void dispose() {
    _ritardo?.cancel();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    ricarica();
  }

  static bool _pagabile(Map<String, dynamic> f) =>
      !Api.staff && f['nota_credito'] != true && f['stato'] != 'pagata' && ((f['da_pagare'] as num?) ?? 0) > 0;

  double get _totaleScelte =>
      _righe.where((f) => _scelte.contains(f['id'])).fold(0.0, (s, f) => s + ((f['da_pagare'] as num?) ?? 0));

  void _scegli(Map<String, dynamic> f) =>
      setState(() => _scelte.contains(f['id']) ? _scelte.remove(f['id']) : _scelte.add(f['id'] as int));

  Future<void> _pagaScelte() async {
    final totale = _totaleScelte;
    final metodi = [
      if (_credito['attivo'] == true && ((_credito['saldo'] as num?) ?? 0) >= totale) 'credito',
      'carta',
      'bonifico',
    ];
    final cambiato = await pagaCon(context, metodi, (m) => Api.pagaFatture(_scelte.toList(), m));
    if (cambiato) widget.cambiato();
  }

  Future<void> ricarica() async {
    _giro++;
    if (!Api.staff) {
      Api.credito().then((c) {
        if (mounted) _credito = c;
      }).catchError((_) {});
    }
    setState(() {
      _scelte.clear();
      _righe.clear();
      _pagina = 0;
      _pagine = 1;
      _errore = null;
    });
    await _altre();
  }

  Future<void> _altre() async {
    if ((_attesa && _pagina > 0) || _pagina >= _pagine) return;
    final giro = _giro;
    setState(() => _attesa = true);
    try {
      final r = await Api.fatture(stato: _filtro, pagina: _pagina + 1, cerca: _cerca);
      if (!mounted || giro != _giro) return;
      setState(() {
        if (r['azioni'] is Map) _azioni = (r['azioni'] as Map).cast<String, dynamic>();
        _righe.addAll(((r['fatture'] as List?) ?? []).cast<Map<String, dynamic>>());
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
      });
    } on ErroreApi catch (e) {
      if (!mounted) return;
      await _uscitaSeChiaveScaduta(context, e);
      if (mounted && giro == _giro) setState(() => _errore = e.messaggio ?? Testi.di(context).errore(e.codice));
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  /// Nota 510 V26: un filtro come i chip di prima (bordo sottile, scelto verde chiaro con la
  /// spunta), ma largo quanto un terzo della riga
  Widget _filtroFatture(Testi t, String f) {
    final scelto = _filtro == f;
    return Material(
      color: scelto ? Stile.verde.withValues(alpha: 0.25) : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: Stile.angoli, side: BorderSide(color: context.colori.bordo)),
      child: InkWell(
        borderRadius: Stile.angoli,
        onTap: () {
          _filtro = f;
          ricarica();
        },
        child: SizedBox(
          height: 36,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (scelto) ...[Icon(Icons.check, size: 16, color: context.colori.testo), const SizedBox(width: 4)],
            Flexible(
              child: Text(t.t('filtro_fatture_${f.isEmpty ? 'tutte' : f}'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: context.colori.testo)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Testi.di(context);
    return Column(children: [
      if (Api.staff)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            decoration: InputDecoration(
                isDense: true, prefixIcon: const Icon(Icons.search), hintText: TestiAdmin.t('cerca_fatture')),
            onChanged: (v) {
              _cerca = v.trim();
              _ritardo?.cancel();
              _ritardo = Timer(const Duration(milliseconds: 400), ricarica);
            },
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        // Nota 510 V26: i tre filtri larghi uguali, alla stessa distanza, a tutta larghezza
        // (allineati ai bordi della ricerca e delle card)
        child: Row(children: [
          for (var i = 0; i < _filtri.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: _filtroFatture(t, _filtri[i])),
          ],
        ]),
      ),
      Expanded(
        child: _errore != null && _righe.isEmpty
            ? _Errore(testo: _errore!, riprova: ricarica)
            : _righe.isEmpty
                ? (_attesa
                    ? const Center(child: CircularProgressIndicator())
                    : Center(child: Text(t.t('nessuna_fattura'), style: TextStyle(color: Stile.grigio))))
                : RefreshIndicator(
                    onRefresh: ricarica,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _altre();
                        return false;
                      },
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: _righe.length + (_attesa ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i >= _righe.length) {
                            return const Padding(
                                padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
                          }
                          final f = _righe[i];
                          Future<void> apriDettaglio() async {
                            final cambiato = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(builder: (_) => SchermataFattura(id: f['id'] as int)));
                            if (cambiato == true) widget.cambiato();
                          }

                          // Nota 434 V50 V35 (card_le_mie_fatture): in alto data, numero e stato; al centro
                          // scadenza o data di pagamento; in basso l'icona PDF e l'importo, rosso se da pagare.
                          // Nota 460: accanto al PDF il numero delle spedizioni (dalla nota 437 lo manda il server).
                          final spedizioni = _numeroSpedizioni(f, t);
                          final pagamento = f['stato'] == 'pagata'
                              ? (f['pagata_il'] != null ? '${t.t('pagata_il')} ${_data(f['pagata_il'])}' : '')
                              : (f['scadenza'] != null ? '${t.t('scadenza')} ${_data(f['scadenza'])}' : '');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: CardConFascia(
                              onTap: apriDettaglio,
                              sinistra: _data(f['data']),
                              centro: _numeroFattura(f, t),
                              destra: StatoCard(_statoFattura(f, t), colore: _coloreFattura(context, f)),
                              corpo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                // Nota 434 V50 V47 V4: la casella per scegliere le fatture da pagare insieme
                                // sta in alto a destra, sopra l'importo
                                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  // Nota 510 V8: per lo staff anche il cliente
                                  if (Api.staff && f['cliente'] != null)
                                    Expanded(
                                        child: EtichettaValore(
                                            TestiAdmin.t('cliente'), [Api.nomeProprio('${f['cliente']}')],
                                            grassetto: true)),
                                  Expanded(
                                    child: pagamento.isNotEmpty
                                        ? EtichettaValore(t.t('fatture_pagamento'), [pagamento])
                                        : const SizedBox.shrink(),
                                  ),
                                  // Nota 373 V5: fatture scelte per pagarle insieme
                                  if (_pagabile(f))
                                    SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: Checkbox(
                                        value: _scelte.contains(f['id']),
                                        activeColor: Stile.verde,
                                        visualDensity: VisualDensity.compact,
                                        onChanged: (_) => _scegli(f),
                                      ),
                                    ),
                                ]),
                                const SizedBox(height: 10),
                                Row(children: [
                                  // Nota 373 V6: il PDF si apre subito (staff: col permesso di stampare)
                                  if (f['pdf'] != null && (!Api.staff || _azioni['stampa'] == true))
                                    InkWell(
                                      onTap: _pdfAperto != null
                                          ? null
                                          : () async {
                                              setState(() => _pdfAperto = f['id']);
                                              await apriPdfFattura(context, '${f['pdf']}', '${f['numero']}');
                                              if (mounted) setState(() => _pdfAperto = null);
                                            },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 2),
                                        child: _pdfAperto == f['id']
                                            ? const SizedBox(
                                                width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                                            : Tooltip(message: t.t('apri_pdf'), child: const IconaPdf(altezza: 26)),
                                      ),
                                    ),
                                  if (spedizioni.isNotEmpty) ...[
                                    if (f['pdf'] != null) const SizedBox(width: 12),
                                    Text(spedizioni, style: TextStyle(fontSize: 13, color: ColoriCard.tenue(context))),
                                  ],
                                  const Spacer(),
                                  Text(_euro(f['totale'] as num?, t),
                                      style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: _daPagare(f) ? ColoriCard.daPagare(context) : context.colori.testo)),
                                ]),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
      ),
      if (_scelte.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          // nota 434 V50 V36 V2: verde pieno in rilievo
          child: PulsanteInRilievo(
            onPressed: _pagaScelte,
            child: Text('${t.t('paga')} ${_scelte.length} · ${_euro(_totaleScelte, t)}'),
          ),
        ),
    ]);
  }
}

/// Dettaglio di una fattura: righe, totali, PDF e «Paga» se e' da pagare.
class SchermataFattura extends StatefulWidget {
  const SchermataFattura({super.key, required this.id});

  final int id;

  @override
  State<SchermataFattura> createState() => _SchermataFatturaState();
}

class _SchermataFatturaState extends State<SchermataFattura> with UnTocco<SchermataFattura> {
  Map<String, dynamic>? _f;
  Map<String, dynamic> _credito = {};
  bool _attesa = true;
  bool _pdf = false;
  bool _cambiato = false;
  String? _errore;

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
      final r = await Future.wait([
        Api.fattura(widget.id),
        // lo staff non ha un credito suo
        Api.staff
            ? Future.value(<String, dynamic>{'attivo': false})
            : Api.credito().catchError((_) => <String, dynamic>{'attivo': false})
      ]);
      if (mounted) {
        setState(() {
          _f = r[0];
          _credito = r[1];
        });
      }
    } on ErroreApi catch (e) {
      if (!mounted) return;
      await _uscitaSeChiaveScaduta(context, e);
      if (mounted) setState(() => _errore = e.messaggio ?? Testi.di(context).errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Nota 510 V26: i dati di intestazione del cliente (come nella fattura), raccolti insieme
  List<String> _righeCliente(Map<String, dynamic> f) {
    final c = ((f['intestazione_cliente'] as Map?) ?? const {}).cast<String, dynamic>();
    String v(String k) => '${c[k] ?? ''}'.trim();
    String unisci(List<String> parti, [String sep = ' · ']) => parti.where((p) => p.trim().isNotEmpty).join(sep);
    final societa = v('societa').isNotEmpty ? v('societa') : '${f['cliente'] ?? ''}'.trim();
    final provincia = v('provincia').isEmpty ? '' : '(${v('provincia')})';
    final piva = v('partita_iva');
    final cf = v('codice_fiscale');
    return [
      Api.nomeProprio(societa),
      v('indirizzo'),
      unisci([unisci([v('cap'), v('citta'), provincia], ' '), v('nazione')]),
      unisci([
        if (piva.isNotEmpty) '${TestiAdmin.t('piva_breve')} $piva',
        if (cf.isNotEmpty && cf != piva) '${TestiAdmin.t('cf_breve')} $cf',
      ]),
      unisci([
        if (v('codice_cliente').isNotEmpty) '${TestiAdmin.t('codice_cliente_breve')} ${v('codice_cliente')}',
        if (v('codice_sdi').isNotEmpty) '${TestiAdmin.t('sdi_breve')} ${v('codice_sdi')}',
      ]),
      unisci([v('email'), if (v('pec').isNotEmpty) '${TestiAdmin.t('pec_breve')} ${v('pec')}']),
      if (v('telefono').isNotEmpty) '${TestiAdmin.t('tel_breve')} ${v('telefono')}',
    ];
  }

  /// Nota 510 V26: la stessa schermata della spedizione (data e modalita'), salvata con l'indirizzo
  /// del pagamento della fattura del gestionale
  Future<void> _registraPagamento() async {
    final f = _f!;
    final fatto = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataRegistraPagamento(
              stato: {'data_pagamento': f['data_pagamento'], 'modalita_pagamento': f['modalita_pagamento'], 'modalita': f['modalita']},
              salva: (data, modalita) => Api.registraPagamentoFattura(widget.id, data, modalita),
            )));
    if (fatto == true && mounted) {
      _cambiato = true;
      _carica();
    }
  }

  Future<void> _apriPdf() async {
    setState(() => _pdf = true);
    await apriPdfFattura(context, '${_f!['pdf']}', '${_f!['numero']}');
    if (mounted) setState(() => _pdf = false);
  }

  Future<void> _paga() async {
    final f = _f!;
    final daPagare = (f['da_pagare'] as num?) ?? 0;
    final metodi = [
      if (_credito['attivo'] == true && ((_credito['saldo'] as num?) ?? 0) >= daPagare) 'credito',
      'carta',
      'bonifico',
    ];
    if (await pagaCon(context, metodi, (m) => Api.pagaFatture([widget.id], m))) {
      _cambiato = true;
      await _carica();
    }
  }

  /// Nota 510 V8, staff: Invia fattura per email (indirizzo del cliente, modificabile) o WhatsApp.
  /// L'email la manda il gestionale davvero; WhatsApp apre solo il messaggio pronto.
  Future<void> _invia() async {
    final t = Testi.di(context);
    final f = _f!;
    final modo = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Text(TestiAdmin.t('invia_fattura'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ),
          ListTile(
              leading: Icon(Icons.email_outlined, color: Stile.verde),
              title: Text(TestiAdmin.t('per_email')),
              subtitle: f['email_cliente'] != null ? Text('${f['email_cliente']}') : null,
              onTap: () => Navigator.pop(c, 'email')),
          ListTile(
              leading: Icon(Icons.chat_outlined, color: Stile.verde),
              title: const Text('WhatsApp'),
              subtitle: f['telefono_cliente'] != null ? Text('${f['telefono_cliente']}') : null,
              onTap: () => Navigator.pop(c, 'whatsapp')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (modo == null || !mounted) return;
    try {
      if (modo == 'whatsapp') {
        final r = await Api.whatsappFattura(widget.id);
        if (r['url'] != null) await launchUrl(Uri.parse('${r['url']}'), mode: LaunchMode.externalApplication);
        return;
      }
      final campo = TextEditingController(text: '${f['email_cliente'] ?? ''}');
      final email = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          title: Text(TestiAdmin.t('invia_fattura')),
          content: TextField(
              controller: campo,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: t.t('email_campo'))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t.t('annulla'))),
            ElevatedButton(onPressed: () => Navigator.pop(c, campo.text.trim()), child: Text(TestiAdmin.t('invia'))),
          ],
        ),
      );
      if (email == null || !email.contains('@') || !mounted) return;
      await Api.inviaFatturaEmail(widget.id, email);
      if (mounted) await _messaggio(context, TestiAdmin.t('fattura_inviata'), riuscito: true);
    } on ErroreApi catch (e) {
      if (mounted) await _messaggio(context, e.messaggio ?? t.errore(e.codice), riuscito: false);
    }
  }

  /// Nota 434 V50 V35 (dettaglio_fattura): card con data e stato e scadenza; card importi
  /// (imponibile, IVA, totale rosso se da pagare); «Scarica PDF» grigio a tutta larghezza; righe.
  /// Nota 460: «Intestata a» (nome, partita IVA / codice fiscale, indirizzo) e, in fondo, l'elenco delle
  /// spedizioni della fattura (data · MOS · importo), mandati dal server dalla nota 437.
  /// Il pulsante «Paga» c'era gia' e resta (da confermare con Luca).
  Widget _corpo(BuildContext context, Testi t, Map<String, dynamic> f) {
    final righe = ((f['righe'] as List?) ?? []).cast<Map<String, dynamic>>();
    final spedizioni = ((f['spedizioni_fattura'] as List?) ?? []).whereType<Map>().toList();
    final intestatario = (f['intestatario'] as Map?) ?? {};
    final intestata = [intestatario['nome'], intestatario['partita_iva'], intestatario['indirizzo']]
        .map((v) => v == null ? '' : '$v'.trim())
        .where((v) => v.isNotEmpty)
        .toList();
    // Nota 434 V50 V46: come il riepilogo del gestionale (per aliquota, regola dello SdI) le righe
    // con aliquota 0 sono il non imponibile; l'imponibile e' solo quello delle righe con IVA.
    // I valori sono quelli delle righe mandate dal server, solo raggruppati
    bool conIva(Map<String, dynamic> r) => ((r['aliquota'] as num?) ?? 0) > 0;
    num somma(String campo, {bool? iva}) => righe
        .where((r) => iva == null || conIva(r) == iva)
        .fold<num>(0, (s, r) => s + ((r[campo] as num?) ?? 0));
    final nonImponibile = somma('imponibile', iva: false);
    final aliquote = righe.where(conIva).map((r) => r['aliquota']).whereType<num>().toSet();
    final aliquota = aliquote.length == 1
        ? ' ${aliquote.first == aliquote.first.roundToDouble() ? aliquote.first.toStringAsFixed(0) : aliquote.first}%'
        : '';
    final daPagare = _daPagare(f);
    final colonne = [
      if (f['stato'] != 'pagata') EtichettaValore(t.t('scadenza'), [_data(f['scadenza'])], grassetto: true),
      if (f['pagata_il'] != null) EtichettaValore(t.t('pagata_il'), [_data(f['pagata_il'])], grassetto: true),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      CardConFascia(
        sinistra: _data(f['data']),
        destra: StatoCard(_statoFattura(f, t), colore: _coloreFattura(context, f)),
        corpo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final c in colonne) Expanded(child: c),
            if (colonne.length == 1) const Spacer(),
          ]),
          if (f['causale'] != null) ...[
            if (colonne.isNotEmpty) const SizedBox(height: 10),
            EtichettaValore(t.t('causale'), ['${f['causale']}']),
          ],
          // Nota 510 V8: per lo staff anche il cliente. Nota 510 V26: con tutti i dati di
          // intestazione della fattura del gestionale, raccolti in poche righe
          if (Api.staff && (f['intestazione_cliente'] is Map || f['cliente'] != null)) ...[
            const SizedBox(height: 10),
            EtichettaValore(TestiAdmin.t('cliente'), _righeCliente(f), grassetto: true),
          ] else if (intestata.isNotEmpty) ...[
            // Nota 460: per il cliente «Intestata a» (nome, partita IVA / codice fiscale, indirizzo)
            if (colonne.isNotEmpty || f['causale'] != null) const SizedBox(height: 10),
            EtichettaValore(t.t('intestata_a'), intestata),
          ],
        ]),
      ),
      const SizedBox(height: 24),
      RiquadroCard(
        child: Column(children: [
          if (righe.isNotEmpty) ...[
            RigaCard(t.t('fatture_imponibile'), _euro(somma('imponibile', iva: true), t)),
            RigaCard('${t.t('iva')}$aliquota', _euro(somma('iva'), t)),
            if (nonImponibile != 0) RigaCard(t.t('fatture_non_imponibile'), _euro(nonImponibile, t)),
          ],
          RigaCard(t.t('totale'), _euro(f['totale'] as num?, t),
              grande: true, colore: daPagare ? ColoriCard.daPagare(context) : null),
          if (((f['acconti'] as num?) ?? 0) > 0) RigaCard(t.t('acconti'), _euro(f['acconti'] as num?, t)),
          if (((f['da_pagare'] as num?) ?? 0) > 0) RigaCard(t.t('da_pagare'), _euro(f['da_pagare'] as num?, t)),
        ]),
      ),
      const SizedBox(height: 24),
      // «Scarica PDF»: senza bordo, fondo grigio come la fascia delle card (come «Etichetta»)
      // Nota 510 V8: per lo staff solo col permesso di stampare
      if (!Api.staff || (f['azioni'] as Map?)?['stampa'] == true)
      Material(
        color: context.colori.fascia,
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        child: InkWell(
          borderRadius: Stile.angoli,
          onTap: _pdf ? null : _apriPdf,
          child: SizedBox(
            height: 50,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _pdf
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const IconaPdf(altezza: 24),
              const SizedBox(width: 10),
              Text(t.t('fatture_scarica_pdf'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.colori.testo)),
            ]),
          ),
        ),
      ),
      // Nota 510 V8: Invia fattura, per lo staff col permesso di inviare
      if (Api.staff && (f['azioni'] as Map?)?['invia'] == true) ...[
        const SizedBox(height: 12),
        PulsanteInRilievo(
          onPressed: _invia,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.send, size: 20),
            const SizedBox(width: 12),
            Text(TestiAdmin.t('invia_fattura')),
          ]),
        ),
      ],
      // Nota 510 V26: «Registra pagamento ricevuto» anche dalla fattura da pagare, come nella
      // scheda della spedizione, col permesso del gestionale e con la sua funzione
      if (Api.staff && (f['azioni'] as Map?)?['pagamento'] == true && f['stato'] != 'pagata' && _daPagare(f)) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44), shape: const RoundedRectangleBorder(borderRadius: Stile.angoli)),
          icon: const Icon(Icons.payments_outlined, size: 20),
          label: Text(TestiAdmin.t('registra_pagamento')),
          onPressed: _registraPagamento,
        ),
      ],
      if (f['pagamento'] != null) ...[
        const SizedBox(height: 12),
        // nota 434 V50 V36 V2: «Paga» resta, verde pieno in rilievo
        PulsanteInRilievo(onPressed: occupato ? null : () => unTocco(_paga), child: Text('${t.t('paga')} ${_euro(f['da_pagare'] as num?, t)}')),
      ],
      if (righe.isNotEmpty) ...[
        const SizedBox(height: 24),
        RiquadroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(t.t('righe_fattura'),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ColoriCard.tenue(context))),
            ),
            for (final r in righe)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colori.bordo))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(
                        '${r['descrizione'] ?? ''}${r['spedizioni'] is num && (r['spedizioni'] as num) > 0 ? ' (${r['spedizioni']})' : ''}',
                        style: TextStyle(fontSize: 13, color: context.colori.testo)),
                  ),
                  const SizedBox(width: 12),
                  Text(_euro(r['importo'] as num?, t), style: TextStyle(fontSize: 13, color: context.colori.testo)),
                ]),
              ),
          ]),
        ),
      ],
      if (spedizioni.isNotEmpty) ...[
        const SizedBox(height: 24),
        RiquadroCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('${t.t('spedizioni_della_fattura')} (${spedizioni.length})',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ColoriCard.tenue(context))),
            ),
            // Nota 460: una riga per spedizione, data · MOS a sinistra e importo a destra
            for (final sp in spedizioni)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colori.bordo))),
                child: Row(children: [
                  Expanded(
                    child: Text(
                        [_data(sp['data']), sp['mos'] == null ? '' : 'MOS ${sp['mos']}']
                            .where((v) => v.isNotEmpty)
                            .join(' · '),
                        style: TextStyle(fontSize: 13, color: context.colori.testo)),
                  ),
                  const SizedBox(width: 12),
                  Text(_euro(sp['importo'] as num?, t), style: TextStyle(fontSize: 13, color: context.colori.testo)),
                ]),
              ),
          ]),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final f = _f;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) Navigator.of(context).pop(_cambiato);
      },
      child: Scaffold(
        appBar: barraApp(context, azioni: Api.staff ? const [LenteTrova()] : null, titolo: f == null
            ? t.t('fattura')
            : (_numeroFattura(f, t).startsWith('NC') ? '${t.t('fattura')} ${_numeroFattura(f, t)}' : _numeroFattura(f, t))),
        body: SafeArea(
          child: _attesa && f == null
              ? const Center(child: CircularProgressIndicator())
              : _errore != null
                  ? _Errore(testo: _errore!, riprova: _carica)
                  : _corpo(context, t, f!),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- credito

class _Credito extends StatefulWidget {
  const _Credito({super.key, required this.cambiato});

  final VoidCallback cambiato;

  @override
  State<_Credito> createState() => _CreditoState();
}

class _CreditoState extends State<_Credito> with AutomaticKeepAliveClientMixin {
  Map<String, dynamic>? _c;
  String _sezione = 'movimenti';
  bool _attesa = true;
  String? _errore;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    carica();
  }

  Future<void> carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final c = await Api.credito();
      if (mounted) setState(() => _c = c);
    } on ErroreApi catch (e) {
      if (!mounted) return;
      await _uscitaSeChiaveScaduta(context, e);
      if (mounted) setState(() => _errore = e.messaggio ?? Testi.di(context).errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  Future<double?> _chiediImporto(String titolo, String etichetta, {double? iniziale, String? nota}) async {
    final t = Testi.di(context);
    final campo = TextEditingController(
        text: iniziale == null ? '' : iniziale.toStringAsFixed(2).replaceAll('.', t.lingua == 'en' ? '.' : ','));
    final valore = await showDialog<double>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(titolo, textAlign: TextAlign.center),
        content: TextField(
          controller: campo,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: etichetta, prefixText: '€ '),
        ),
        actions: [
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c), child: Text(t.t('annulla')))),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () => Navigator.pop(c, double.tryParse(campo.text.trim().replaceAll(',', '.'))),
                child: Text(t.t('ok')),
              ),
            ),
          ]),
          // nota 373 V17: sotto i pulsanti, a cosa serve
          if (nota != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(nota, textAlign: TextAlign.center, style: TextStyle(color: context.colori.testo, fontSize: 13)),
            ),
        ],
      ),
    );
    // il campo si libera solo a finestra chiusa del tutto (durante l'animazione di uscita e' ancora in uso)
    Future.delayed(const Duration(seconds: 1), campo.dispose);
    return valore;
  }

  Future<void> _ricarica() async {
    final t = Testi.di(context);
    final importo = await _chiediImporto(t.t('ricarica_credito'), t.t('importo'));
    if (!mounted || importo == null) return;
    if (importo < 10) {
      await _messaggio(context, t.t('ricarica_minima'), riuscito: false);
      return;
    }
    // Nota 434 V6: il messaggio verde solo se la carta e' passata (o col bonifico, che arriva dopo)
    if (await pagaCon(context, ['carta', 'bonifico'], (m) => Api.richiediRicarica(importo, m), soloSeRiuscito: true)) {
      if (mounted) await _messaggio(context, t.t('ricarica_in_attesa'), riuscito: true);
      widget.cambiato();
    }
  }

  Future<void> _soglia() async {
    final t = Testi.di(context);
    final valore = await _chiediImporto(t.t('notifica_soglia'), t.t('soglia_credito'), nota: t.t('soglia_spiegazione'),
        iniziale: (_c?['soglia'] as num?)?.toDouble());
    if (!mounted || valore == null || valore < 0) return;
    try {
      await Api.salvaSoglia(valore);
      await carica();
    } on ErroreApi catch (e) {
      if (mounted) await _messaggio(context, e.messaggio ?? t.errore(e.codice), riuscito: false);
    }
  }

  String _descrizione(Map<String, dynamic> m, Testi t) {
    final tipo = '${m['tipo'] ?? ''}';
    final spedizione = m['spedizione_id'] is num && (m['spedizione_id'] as num) > 0;
    final base = switch (tipo) {
      'ricarica' => t.t('mov_ricarica'),
      'storno' => t.t('mov_storno'),
      'impegno' => t.t('mov_impegno'),
      _ => spedizione ? t.t('mov_spedizione') : t.t('mov_addebito'),
    };
    final dettagli = [
      if (spedizione) 'MOS ${(m['spedizione_id'] as num).toInt()}',
      if ('${m['dest_citta'] ?? ''}'.trim().isNotEmpty) Api.nomeProprio('${m['dest_citta']}'.trim()),
      if (!spedizione && '${m['note'] ?? ''}'.trim().isNotEmpty) '${m['note']}'.trim(),
    ];
    return [base, ...dettagli].join(' · ');
  }

  /// Importi positivi in verde senza «+», negativi col «−»
  Widget _movimento(Map<String, dynamic> m, Testi t) {
    final importo = (m['importo'] as num?) ?? 0;
    final annullato = m['annullato'] == true || m['annullato'] == 1 || m['annullato'] == 1.0;
    final riga = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 64,
          child: Text(_data(m['data_movimento'] ?? m['creato_il']), style: TextStyle(color: Stile.grigio, fontSize: 12)),
        ),
        Expanded(
          child: Text(_descrizione(m, t), style: TextStyle(fontSize: 13, color: annullato ? Stile.grigio : null)),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(
            '${importo < 0 ? '−' : ''}${_euro(importo.abs(), t)}',
            style: TextStyle(fontSize: 13, color: importo > 0 ? Stile.verdeTesto : null),
          ),
          if (m['saldo'] != null) Text(_euro(m['saldo'] as num?, t), style: TextStyle(color: Stile.grigio, fontSize: 11)),
        ]),
      ]),
    );
    // Nota 373 V23: la riga di una spedizione apre il suo dettaglio; tornando il Credito e' dov'era.
    // Se la spedizione e' stata eliminata non c'e' niente da aprire.
    final id = m['spedizione_id'];
    final esiste = m['spedizione_esiste'];
    if (id is! num || id <= 0 || esiste == false || esiste == 0) return riga;
    return InkWell(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => SchermataDettaglioSpedizione(id: id.toInt()))),
      child: riga,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Testi.di(context);
    if (_attesa && _c == null) return const Center(child: CircularProgressIndicator());
    if (_errore != null) return _Errore(testo: _errore!, riprova: carica);
    final c = _c ?? {};
    if (c['attivo'] != true) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(t.t('saldo_non_attivo'), textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio)),
        ),
      );
    }
    final elenco = ((c['movimenti'] as List?) ?? [])
        .cast<Map<String, dynamic>>()
        .where((m) => (m['sezione'] ?? (m['tipo'] == 'ricarica' ? 'ricariche' : 'movimenti')) == _sezione)
        .toList();
    return RefreshIndicator(
      onRefresh: carica,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        _Riquadro(
          child: Row(children: [
            Expanded(child: Text(t.t('saldo'), style: TextStyle(color: Stile.grigio))),
            Text(_euro(c['saldo'] as num?, t),
                style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600, fontSize: 18)),
          ]),
        ),
        _Riquadro(
          onTap: _soglia,
          child: Row(children: [
            // Nota 373 V8: «Soglia di avviso: € …» con la campanellina
            const Icon(Icons.notifications_none, size: 20, color: Stile.verde),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${t.t('soglia_avviso')}: ', style: TextStyle(color: Stile.grigio)),
                TextSpan(text: _euro(c['soglia'] as num?, t)),
              ])),
            ),
            const Icon(Icons.edit_outlined, size: 18, color: Stile.verde),
          ]),
        ),
        const SizedBox(height: 4),
        ElevatedButton.icon(icon: const Icon(Icons.add), label: Text(t.t('ricarica_credito')), onPressed: _ricarica),
        const SizedBox(height: 20),
        const SizedBox(height: 8),
        // Nota 373 V6: ricariche (con i loro storni) nella loro scheda, non fra i movimenti
        _SceltaSezione(
          scelta: _sezione,
          voci: {'movimenti': t.t('movimenti'), 'ricariche': t.t('ricariche')},
          cambia: (v) => setState(() => _sezione = v),
        ),
        const SizedBox(height: 8),
        if (elenco.isEmpty)
          Text(t.t('nessun_movimento'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
        for (final m in elenco) _movimento(m, t),
      ]),
    );
  }
}

// ---------------------------------------------------------------------- pezzi comuni

class _Riquadro extends StatelessWidget {
  const _Riquadro({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          borderRadius: Stile.angoli,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: context.colori.card, border: Border.all(color: context.colori.bordo), borderRadius: Stile.angoli),
            child: child,
          ),
        ),
      );
}

class _Errore extends StatelessWidget {
  const _Errore({required this.testo, required this.riprova});

  final String testo;
  final Future<void> Function() riprova;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(testo, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: riprova, child: Text(Testi.di(context).t('riprova'))),
          ]),
        ),
      );
}

/// Due schede interne (Movimenti / Ricariche): stessa grafica delle schede in alto
class _SceltaSezione extends StatelessWidget {
  const _SceltaSezione({required this.scelta, required this.voci, required this.cambia});

  final String scelta;
  final Map<String, String> voci;
  final ValueChanged<String> cambia;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final v in voci.entries)
          Expanded(
            child: InkWell(
              onTap: () => cambia(v.key),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                        color: scelta == v.key ? Stile.verde : context.colori.bordo, width: scelta == v.key ? 3 : 1),
                  ),
                ),
                child: Text(v.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: scelta == v.key ? Stile.verde : Stile.grigio,
                        fontWeight: scelta == v.key ? FontWeight.w600 : FontWeight.w500)),
              ),
            ),
          ),
      ]);
}
