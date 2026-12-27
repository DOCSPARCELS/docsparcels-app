import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../stile.dart';
import '../testi.dart';
import '../widget/cornice.dart' show CorniceApp;
import 'api.dart';
import 'chiave.dart';

/// Nota 538 V2: assistenza remota nell'app, come sul sito.
///
/// - Il cliente chiede assistenza dal profilo (o l'operatore chiede accesso dal gestionale):
///   all'app compare il codice di 6 cifre da dettare all'operatore. Nessun codice, nessuna vista.
/// - A sessione attiva l'app copia SOLO le sue schermate (non lo schermo del telefono, non la
///   tastiera, non le altre app) e le manda al servizio dell'assistenza che c'e' gia'
///   (scripts/assistenza_collegamento.py); Luca le vede nella stessa pagina del sito.
/// - Veloce: si copia solo quando l'app ridisegna qualcosa, e si mandano solo le strisce cambiate
///   (PNG). Al massimo [_quadriAlSecondo] al secondo, e mai piu' di [_maxInVolo] immagini non
///   ancora viste da Luca: su una rete lenta si saltano le immagini intermedie, non si accumula
///   ritardo.
/// - Campi riservati (password, carta, IBAN, pagina di pagamento, e tutto cio' che sta dentro
///   [Riservato]) coperti NEL TELEFONO, prima dell'invio: nell'immagine c'e' gia' il riquadro grigio.
/// - Il cliente chiude quando vuole con «Chiudi» nella barra in cima.
/// - Nota 714: al posto della barra verde (copriva il menu) un pallino piccolo con le cuffie
///   (nota 714 V3: 40 punti, arancione),
///   sopra le schermate, che il cliente trascina dove vuole; toccandolo si apre un riquadro piccolo
///   con «Assistenza con <operatore>» e «Chiudi».
class AssistenzaRemota extends StatefulWidget {
  const AssistenzaRemota({super.key, required this.child});

  final Widget child;

  static _AssistenzaRemotaState? _stato;

  /// «Richiedi assistenza» del profilo: chiede il codice e lo mostra subito.
  static Future<void> richiedi() async {
    final s = _stato;
    if (s == null) return;
    final dati = await Api.assistenzaRichiedi();
    s._applica(dati);
  }

  /// Solo per le prove: una sessione attiva con [operatore], senza collegarsi al servizio.
  @visibleForTesting
  static void sessioneDiProva(String operatore) {
    final s = _stato;
    if (s == null) return;
    // ignore: invalid_use_of_protected_member
    s.setState(() {
      s._stato = 'attiva';
      s._operatore = operatore;
    });
  }

  @override
  State<AssistenzaRemota> createState() => _AssistenzaRemotaState();
}

/// Tutto cio' che sta qui dentro arriva a Luca coperto da un riquadro grigio.
class Riservato extends StatelessWidget {
  const Riservato({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

const _secondiRiposo = 8;
const _secondiAttivo = 2;
const _quadriAlSecondo = 15;
const _maxInVolo = 2;
// Le schermate si copiano a 1 pixel per punto (l'app le ridisegna a quella misura, il testo resta
// nitido): leggere da copiare, comprimere e mandare
const _rapporto = 1.0;
// Quando cambia gran parte dello schermo (scorrimento, schermata nuova, animazioni) parte subito
// un'immagine a mezza risoluzione di tutta la schermata: pesa un quarto, arriva prima e ne arrivano
// di piu' al secondo. Fermo lo schermo per [_msNitida] ms parte l'immagine nitida delle parti
// cambiate. I cambiamenti piccoli (un pulsante, una lettera) partono subito nitidi.
const _rapportoMovimento = 0.5;
const _quotaGrande = 0.25;
const _msNitida = 280;
const _coloreCopertura = Color(0xFF5B6770);

class _AssistenzaRemotaState extends State<AssistenzaRemota> with WidgetsBindingObserver {
  final _chiaveCattura = GlobalKey();
  Timer? _timerStato;
  bool _inPrimoPiano = true;
  String _stato = 'nessuna';
  String? _codice;
  String _operatore = '';
  String _avviataDa = 'cliente';
  _Trasmissione? _trasmissione;
  final _freccia = ValueNotifier<Offset?>(null);

  /// Nota 714: dove sta il pallino, come frazione dello spazio permesso (0..1 in larghezza e in
  /// altezza): cambiando pagina o girando lo schermo resta nello stesso punto relativo. null =
  /// posizione di partenza (in alto a destra). Vale per la sessione: finita, si riparte da capo.
  Offset? _posPallino;
  bool _riquadroAperto = false;
  Offset _presa = Offset.zero; // dove il dito ha preso il pallino: lo segue senza scatti

  @override
  void initState() {
    super.initState();
    AssistenzaRemota._stato = this;
    WidgetsBinding.instance.addObserver(this);
    _programma(2);
  }

  @override
  void dispose() {
    AssistenzaRemota._stato = null;
    WidgetsBinding.instance.removeObserver(this);
    _timerStato?.cancel();
    _trasmissione?.ferma();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState stato) {
    // L'app in secondo piano non chiede niente al gestionale; la sessione si chiude da sola
    // dopo 2 minuti senza notizie (come sul sito quando si chiude la pagina)
    _inPrimoPiano = stato == AppLifecycleState.resumed;
    if (_inPrimoPiano) _programma(0);
  }

  void _programma(int secondi) {
    _timerStato?.cancel();
    _timerStato = Timer(Duration(seconds: secondi), _controlla);
  }

  Future<void> _controlla() async {
    var prossimo = _secondiRiposo;
    try {
      // Solo il cliente vero entrato con la chiave: lo staff e chi non e' entrato non chiedono niente
      if (_inPrimoPiano && !Api.staff && (await ArchivioChiave.leggi() ?? '').isNotEmpty) {
        _applica(await Api.assistenzaStato());
        prossimo = _stato == 'nessuna' ? _secondiRiposo : _secondiAttivo;
      }
    } on ErroreApi catch (e) {
      // 403: visualizzatore o staff, non serve chiedere di nuovo spesso
      prossimo = e.stato == 403 ? 60 : _secondiRiposo;
      if (_stato != 'nessuna') _applica({'stato': 'nessuna'});
    } catch (_) {}
    if (mounted && _inPrimoPiano) _programma(prossimo);
  }

  void _applica(Map<String, dynamic> d) {
    if (!mounted) return;
    final stato = '${d['stato'] ?? 'nessuna'}';
    setState(() {
      _stato = stato;
      _codice = d['codice'] as String?;
      _operatore = '${d['operatore'] ?? ''}';
      _avviataDa = '${d['avviata_da'] ?? 'cliente'}';
    });
    if (stato == 'attiva') {
      _trasmissione ??= _Trasmissione(_chiaveCattura, _freccia, () {
        // chiusa dall'altra parte: si rilegge subito lo stato
        _trasmissione = null;
        _programma(0);
      })
        ..avvia();
    } else {
      _trasmissione?.ferma();
      _trasmissione = null;
      _freccia.value = null;
      _posPallino = null;
      _riquadroAperto = false;
    }
    if (stato != 'nessuna') _programma(_secondiAttivo);
  }

  Future<void> _chiudi() async {
    _trasmissione?.ferma();
    _trasmissione = null;
    _freccia.value = null;
    setState(() {
      _stato = 'nessuna';
      _posPallino = null;
      _riquadroAperto = false;
    });
    try {
      await Api.assistenzaChiudi();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Stack(children: [
      Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _trasmissione?.tocco(e.localPosition, true),
        onPointerMove: (e) => _trasmissione?.tocco(e.localPosition, true, spostamento: true),
        onPointerUp: (e) => _trasmissione?.tocco(e.localPosition, false),
        onPointerCancel: (e) => _trasmissione?.tocco(e.localPosition, false),
        child: RepaintBoundary(key: _chiaveCattura, child: widget.child),
      ),
      // Freccia di Luca: sopra l'app, fuori dalla copia
      Positioned.fill(
        child: IgnorePointer(
          child: ValueListenableBuilder<Offset?>(
            valueListenable: _freccia,
            builder: (_, punto, __) => punto == null
                ? const SizedBox.shrink()
                : CustomPaint(painter: _DisegnoFreccia(punto)),
          ),
        ),
      ),
      if (_stato == 'in_attesa' && _codice != null) _riquadroCodice(context, t),
      if (_stato == 'attiva') ..._pallinoSessione(context, t),
    ]);
  }

  Widget _riquadroCodice(BuildContext context, Testi t) {
    final testo = _avviataDa == 'operatore'
        ? t.t('assistenza_chiede').replaceAll('{operatore}', _operatore.isEmpty ? 'Doc\'s & Parcels' : _operatore)
        : t.t('assistenza_detta');
    return Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.of(context).padding.bottom + 40,
      child: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(8),
        color: Stile.blu,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Icon(Icons.support_agent, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(t.t('assistenza_remota'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(testo, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13)),
            const SizedBox(height: 8),
            Text(_codice!.replaceAllMapped(RegExp(r'^(\d{3})(\d{3})$'), (m) => '${m[1]} ${m[2]}'),
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: 4)),
            const SizedBox(height: 2),
            Text(t.t('assistenza_solo_app'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            TextButton(
              onPressed: _chiudi,
              child: Text(_avviataDa == 'operatore' ? t.t('assistenza_rifiuta') : t.t('annulla'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- nota 714: pallino della sessione

  static const _pallinoTocco = 44.0; // area che sente il dito (non si vede)
  static const _pallinoVisto = 40.0; // pallino disegnato (nota 714 V3: era 28)
  static const _iconaPallino = 23.0; // cuffie in proporzione (16 su 28)

  /// Nota 714 V3: pallino e riquadro arancioni (erano verdi), cuffie e scritte bianche; non dipende
  /// dal tema, si legge uguale nel chiaro e nello scuro
  static const arancione = Color(0xFFE8650A);
  static const _margine = 4.0;

  /// Lo spazio dove il pallino puo' stare (angolo in alto a sinistra dell'area di tocco): sotto la
  /// barra blu e la testata delle schermate, sopra il menu in basso e la riga «Doc's & Parcels ®»;
  /// con la tastiera aperta sopra la tastiera e la barra «Fine» dell'iPhone.
  Rect _spazioPallino(MediaQueryData mq) {
    final tastiera = mq.viewInsets.bottom > 0;
    final alto = mq.padding.top + 34 + 64 + _margine; // barra blu della cornice + testata (barraApp)
    final basso = tastiera
        ? mq.size.height - mq.viewInsets.bottom - CorniceApp.altezzaFine - _margine
        : mq.size.height - mq.padding.bottom - 30 - 80 - _margine; // riga in fondo + menu (NavigationBar)
    final sinistra = mq.padding.left + _margine;
    final destra = mq.size.width - mq.padding.right - _margine - _pallinoTocco;
    return Rect.fromLTRB(sinistra, alto, math.max(sinistra, destra), math.max(alto, basso - _pallinoTocco));
  }

  Offset _puntoPallino(Rect spazio) {
    final f = _posPallino ?? const Offset(1, 0); // partenza: in alto a destra, vicino al bordo
    return Offset(spazio.left + spazio.width * f.dx.clamp(0.0, 1.0), spazio.top + spazio.height * f.dy.clamp(0.0, 1.0));
  }

  void _spostaPallino(Rect spazio, Offset punto) {
    final x = punto.dx.clamp(spazio.left, spazio.right);
    final y = punto.dy.clamp(spazio.top, spazio.bottom);
    setState(() => _posPallino = Offset(spazio.width > 0 ? (x - spazio.left) / spazio.width : 1,
        spazio.height > 0 ? (y - spazio.top) / spazio.height : 0));
  }

  List<Widget> _pallinoSessione(BuildContext context, Testi t) {
    final mq = MediaQuery.of(context);
    final spazio = _spazioPallino(mq);
    final punto = _puntoPallino(spazio);
    final testo = t.t('assistenza_in_corso').replaceAll('{operatore}', _operatore);
    final pallino = Positioned(
      key: const ValueKey('pallino_assistenza'),
      left: punto.dx,
      top: punto.dy,
      width: _pallinoTocco,
      height: _pallinoTocco,
      child: Semantics(
        button: true,
        label: '${t.t('assistenza_remota')}. $testo',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () => setState(() => _riquadroAperto = !_riquadroAperto),
          // trascinando il riquadro si chiude e niente arriva alle schermate sotto; il pallino
          // resta sotto il dito (anche il tratto prima che il trascinamento parta)
          onPanDown: (d) => _presa = d.globalPosition - punto,
          onPanStart: (_) => setState(() => _riquadroAperto = false),
          onPanUpdate: (d) => _spostaPallino(spazio, d.globalPosition - _presa),
          onPanEnd: (_) => _spostaPallino(spazio, _puntoPallino(spazio)),
          child: const Center(
            child: Material(
              elevation: 4,
              color: arancione,
              shape: CircleBorder(),
              child: SizedBox(
                width: _pallinoVisto,
                height: _pallinoVisto,
                child: Icon(Icons.headset_mic, color: Colors.white, size: _iconaPallino),
              ),
            ),
          ),
        ),
      ),
    );
    if (!_riquadroAperto) return [pallino];
    // Riquadro piccolo vicino al pallino: sotto se c'e' posto, se no sopra; dentro lo schermo
    final largo = math.min(260.0, mq.size.width - 24);
    final sinistra = (punto.dx + _pallinoTocco - largo).clamp(12.0, mq.size.width - largo - 12);
    final sotto = punto.dy + _pallinoTocco + 120 < spazio.bottom + _pallinoTocco;
    return [
      // un tocco fuori lo richiude
      Positioned.fill(
        key: const ValueKey('fuori_riquadro_assistenza'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () => setState(() => _riquadroAperto = false),
        ),
      ),
      Positioned(
        key: const ValueKey('riquadro_assistenza'),
        left: sinistra,
        width: largo,
        top: sotto ? punto.dy + _pallinoTocco : null,
        bottom: sotto ? null : mq.size.height - punto.dy,
        child: Material(
          elevation: 8,
          color: arancione,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
            child: Row(children: [
              const Icon(Icons.headset_mic, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(testo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              TextButton(
                onPressed: _chiudi,
                child: Text(t.t('chiudi'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
      pallino,
    ];
  }
}

/// La freccia di Luca, come il puntatore del mouse, rossa col bordo bianco.
class _DisegnoFreccia extends CustomPainter {
  _DisegnoFreccia(this.punto);

  final Offset punto;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(0, 22)
      ..lineTo(6, 17)
      ..lineTo(10, 26)
      ..lineTo(14, 24)
      ..lineTo(10, 15)
      ..lineTo(17, 15)
      ..close();
    canvas.save();
    canvas.translate(punto.dx, punto.dy);
    canvas.drawPath(p, Paint()..color = const Color(0xFFE53935));
    canvas.drawPath(p, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DisegnoFreccia vecchio) => vecchio.punto != punto;
}

/// Collegamento con il servizio dell'assistenza e copia delle schermate.
class _Trasmissione {
  _Trasmissione(this._chiave, this._freccia, this._chiusa);

  final GlobalKey _chiave;
  final ValueNotifier<Offset?> _freccia;
  final VoidCallback _chiusa;

  WebSocketChannel? _ws;
  StreamSubscription? _ascolto;
  bool _attiva = false;
  bool _sporco = true;
  bool _inCorso = false;
  Timer? _timerCattura;
  Timer? _timerAttesa;
  Timer? _riprova;
  int _numero = 0;
  int _sporcoDa = 0;
  int _catture = 0;
  int _ultimoVisto = 0;
  DateTime _ultimoInvio = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _ultimoTocco = DateTime.fromMillisecondsSinceEpoch(0);
  Uint32List? _precedente;
  int _larghezza = 0, _altezza = 0;
  Uint32List? _ultimaCopia;
  bool _vuoleNitida = false;
  Timer? _timerNitida;
  int _ultimaMossa = 0;
  double _passoMosse = 0;
  static bool _richiamoFotogramma = false;
  static _Trasmissione? _corrente;

  void avvia() {
    _attiva = true;
    _corrente = this;
    if (!_richiamoFotogramma) {
      // Ogni volta che l'app disegna qualcosa la schermata va ricopiata (il richiamo non si toglie:
      // dopo la sessione non fa niente)
      _richiamoFotogramma = true;
      SchedulerBinding.instance.addPersistentFrameCallback((_) => _corrente?._fotogramma());
    }
    _collega();
  }

  void ferma() {
    _attiva = false;
    if (_corrente == this) _corrente = null;
    _timerCattura?.cancel();
    _timerAttesa?.cancel();
    _timerNitida?.cancel();
    _riprova?.cancel();
    _ascolto?.cancel();
    try {
      _ws?.sink.close();
    } catch (_) {}
    _ws = null;
    _freccia.value = null;
  }

  Future<void> _collega() async {
    if (!_attiva) return;
    try {
      final b = await Api.assistenzaBiglietto();
      if (!_attiva) return;
      final uri = Uri.parse('${b['indirizzo']}?b=${Uri.encodeQueryComponent('${b['biglietto']}')}');
      final ws = WebSocketChannel.connect(uri);
      await ws.ready;
      if (!_attiva) {
        ws.sink.close();
        return;
      }
      _ws = ws;
      _ascolto = ws.stream.listen(_messaggio, onDone: _caduto, onError: (_) => _caduto());
      // Chi guarda deve vedere subito tutta la schermata
      _ricomincia();
    } catch (_) {
      _caduto();
    }
  }

  void _caduto() {
    _ws = null;
    if (!_attiva) return;
    _riprova?.cancel();
    _riprova = Timer(const Duration(seconds: 3), _collega);
  }

  void _ricomincia() {
    _precedente = null;
    _ultimaCopia = null;
    _ultimoVisto = _numero;
    _sporco = true;
    _programma();
  }

  void _messaggio(dynamic dato) {
    Map<String, dynamic> d;
    try {
      d = jsonDecode(dato as String) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (d['tipo']) {
      case 'visto':
        _ultimoVisto = math.max(_ultimoVisto, (d['n'] as num?)?.toInt() ?? 0);
        _timerAttesa?.cancel();
        _timerAttesa = null;
        _programma();
      case 'istantanea':
        _ricomincia();
      case 'puntatore':
        _freccia.value = d['visibile'] == true
            ? Offset(((d['x'] as num?) ?? 0) / _rapporto, ((d['y'] as num?) ?? 0) / _rapporto)
            : null;
      case 'chiusa':
        ferma();
        _chiusa();
    }
  }

  void _manda(Map<String, dynamic> m) {
    try {
      _ws?.sink.add(jsonEncode(m));
    } catch (_) {}
  }

  /// Tocchi del cliente: Luca li vede come un cerchio arancione
  void tocco(Offset punto, bool giu, {bool spostamento = false}) {
    if (_ws == null) return;
    final adesso = DateTime.now();
    if (spostamento && adesso.difference(_ultimoTocco).inMilliseconds < 40) return;
    _ultimoTocco = adesso;
    _manda({
      'tipo': 'schermo',
      'tocco': {'x': (punto.dx * _rapporto).round(), 'y': (punto.dy * _rapporto).round(), 'giu': giu},
    });
  }

  void _fotogramma() {
    if (!_attiva) return;
    if (!_sporco) _sporcoDa = DateTime.now().millisecondsSinceEpoch;
    _sporco = true;
    _programma();
  }

  void _programma() {
    if (!_attiva || _ws == null || _inCorso || _timerCattura != null || !_sporco) return;
    // Su una rete lenta non si accumulano immagini: si aspetta che Luca abbia visto le ultime
    if (_numero - _ultimoVisto >= _maxInVolo) {
      // se una conferma si perde, dopo 3 secondi si riparte (il «visto» toglie l'attesa)
      _timerAttesa ??= Timer(const Duration(seconds: 3), () {
        _timerAttesa = null;
        if (_numero - _ultimoVisto >= _maxInVolo) _ricomincia();
      });
      return;
    }
    final passati = DateTime.now().difference(_ultimoInvio).inMilliseconds;
    final attesa = math.max(0, (1000 ~/ _quadriAlSecondo) - passati);
    // Il richiamo arriva a fotogramma gia' disegnato: si copia subito (con scheduleTask si
    // aspettavano ~100 ms in piu')
    _timerCattura = Timer(Duration(milliseconds: attesa), () {
      _timerCattura = null;
      _cattura();
    });
  }

  Future<void> _cattura() async {
    if (!_attiva || _inCorso || !_sporco) return;
    final contesto = _chiave.currentContext;
    final radice = contesto?.findRenderObject();
    if (contesto == null || radice is! RenderRepaintBoundary || !radice.hasSize) return;
    _inCorso = true;
    _sporco = false;
    _ultimoInvio = DateTime.now();
    final inizio = DateTime.now().millisecondsSinceEpoch;
    final cronometro = Stopwatch()..start();
    final tempi = <String, int>{'dal_disegno': inizio - _sporcoDa, 'catture': ++_catture};
    try {
      // I riquadri riservati si leggono nello stesso istante della copia
      final coperti = _riservati(contesto as Element, radice);
      final quadro = await radice.toImage(pixelRatio: _rapporto);
      tempi['copia'] = cronometro.elapsedMilliseconds;
      final w = quadro.width, h = quadro.height;
      // Il confronto si fa sulla copia cosi' com'e' (resta solo in memoria nel telefono); i riquadri
      // riservati si coprono in ogni pezzo PRIMA di comprimerlo: nel pezzo mandato non ci sono mai
      final dati = await quadro.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (dati == null) {
        quadro.dispose();
        return;
      }
      tempi['pixel'] = cronometro.elapsedMilliseconds;
      final pixel = Uint32List.fromList(dati.buffer.asUint32List(dati.offsetInBytes, w * h));
      final intero = _precedente == null || _larghezza != w || _altezza != h;
      final ultima = _ultimaCopia;
      final nuovo = intero || ultima == null || ultima.length != pixel.length || _cambiate(ultima, pixel, w, h).isNotEmpty;
      _ultimaCopia = pixel;
      final pezzi = <Map<String, dynamic>>[];
      var mosso = false;
      if (intero) {
        final png = await _ritaglia(quadro, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), coperti, _rapporto);
        if (png != null) pezzi.add({'x': 0, 'y': 0, 'w': w, 'h': h, 'png': base64Encode(png)});
        _precedente = pixel;
        _larghezza = w;
        _altezza = h;
      } else if (nuovo || _vuoleNitida) {
        final strisce = _cambiate(_precedente!, pixel, w, h);
        final area = strisce.fold<double>(0, (s, r) => s + r.width * r.height);
        tempi['confronto'] = cronometro.elapsedMilliseconds;
        if (nuovo && !_vuoleNitida && area > w * h * _quotaGrande) {
          // Grande cambiamento: tutta la schermata a mezza risoluzione, la nitida dopo
          mosso = true;
          final png = await _ritaglia(quadro, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), coperti, _rapporto,
              scala: _rapportoMovimento);
          if (png != null) pezzi.add({'x': 0, 'y': 0, 'w': w, 'h': h, 'png': base64Encode(png)});
        } else {
          for (final r in strisce) {
            final png = await _ritaglia(quadro, r, coperti, _rapporto);
            if (png == null) continue;
            pezzi.add({'x': r.left.toInt(), 'y': r.top.toInt(), 'w': r.width.toInt(), 'h': r.height.toInt(), 'png': base64Encode(png)});
          }
          _precedente = pixel;
          _vuoleNitida = false;
        }
      }
      quadro.dispose();
      tempi['png'] = cronometro.elapsedMilliseconds;
      if (mosso) {
        // Quando lo schermo resta fermo parte l'immagine nitida delle parti cambiate. Su una rete
        // lenta le immagini mosse arrivano piu' distanziate: si aspetta di piu', cosi' la nitida
        // (piu' pesante) non parte a meta' scorrimento
        final passo = _ultimaMossa == 0 ? 0 : inizio - _ultimaMossa;
        if (passo > 0 && passo < 2000) _passoMosse = _passoMosse == 0 ? passo.toDouble() : _passoMosse * 0.7 + passo * 0.3;
        _ultimaMossa = inizio;
        final attesaNitida = math.min(700, math.max(_msNitida, (_passoMosse * 1.5).round()));
        _timerNitida?.cancel();
        _timerNitida = Timer(Duration(milliseconds: attesaNitida), () {
          _timerNitida = null;
          _vuoleNitida = true;
          _sporco = true;
          _programma();
        });
      }
      if (!_attiva || pezzi.isEmpty) return;
      _numero++;
      _catture = 0;
      _manda({'tipo': 'schermo', 'n': _numero, 'l': _larghezza, 'a': _altezza, 'r': _rapporto, 't': inizio,
              'intero': intero, 'mosso': mosso, 'ms': tempi, 'pezzi': pezzi});
    } catch (_) {
      _precedente = null;
    } finally {
      _inCorso = false;
      _programma();
    }
  }

  /// Riquadri da coprire, in punti dell'app: password e carte (EditableText nascosti o con
  /// suggerimenti di compilazione da carta/password) e tutto cio' che sta dentro [Riservato].
  /// Le schermate fuori vista (sotto una schermata piena) non si guardano.
  static List<Rect> _riservati(Element radiceElemento, RenderBox radice) {
    final out = <Rect>[];
    const suggerimenti = {
      AutofillHints.password, AutofillHints.newPassword, AutofillHints.creditCardNumber,
      AutofillHints.creditCardSecurityCode, AutofillHints.creditCardExpirationDate,
      AutofillHints.creditCardExpirationMonth, AutofillHints.creditCardExpirationYear,
      AutofillHints.oneTimeCode,
    };
    void visita(Element e) {
      final w = e.widget;
      if (w is TickerMode && !w.enabled) return;
      if (w is Offstage && w.offstage) return;
      final copri = w is Riservato ||
          (w is EditableText && (w.obscureText || (w.autofillHints?.any(suggerimenti.contains) ?? false)));
      if (copri) {
        final ro = e.findRenderObject();
        if (ro is RenderBox && ro.attached && ro.hasSize) {
          try {
            out.add(MatrixUtils.transformRect(ro.getTransformTo(radice), Offset.zero & ro.size));
          } catch (_) {}
        }
        if (w is Riservato) return;
      }
      e.visitChildren(visita);
    }

    radiceElemento.visitChildren(visita);
    return out;
  }

  /// Riquadri grigi con «riservato» sopra i campi da non mostrare (coordinate della copia).
  static void _copri(Canvas tela, List<Rect> coperti, double rapporto) {
    final colore = Paint()..color = _coloreCopertura;
    for (final r in coperti) {
      final s = Rect.fromLTRB(r.left * rapporto, r.top * rapporto, r.right * rapporto, r.bottom * rapporto)
          .inflate(2);
      tela.drawRect(s, colore);
      if (s.height >= 16 && s.width >= 60) {
        final b = ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: 12 * rapporto, maxLines: 1))
          ..pushStyle(ui.TextStyle(color: Colors.white))
          ..addText('🔒 riservato');
        final par = b.build()..layout(ui.ParagraphConstraints(width: s.width));
        tela.drawParagraph(par, Offset(s.left + 8, s.center.dy - par.height / 2));
      }
    }
  }

  /// Un pezzo della copia, con i riquadri riservati gia' coperti, in PNG. Con [scala] < 1 il pezzo
  /// si rimpicciolisce (immagini «in movimento»).
  static Future<Uint8List?> _ritaglia(ui.Image quadro, Rect r, List<Rect> coperti, double rapporto,
      {double scala = 1}) async {
    final registro = ui.PictureRecorder();
    final tela = Canvas(registro);
    if (scala != 1) tela.scale(scala);
    tela.drawImageRect(quadro, r, Offset.zero & r.size, Paint()..filterQuality = FilterQuality.medium);
    final dentro = coperti.where((c) => c.overlaps(Rect.fromLTRB(r.left / rapporto, r.top / rapporto,
        r.right / rapporto, r.bottom / rapporto))).toList();
    if (dentro.isNotEmpty) {
      tela.translate(-r.left, -r.top);
      _copri(tela, dentro, rapporto);
    }
    final pezzo = await registro.endRecording()
        .toImage(math.max(1, (r.width * scala).round()), math.max(1, (r.height * scala).round()));
    final png = await pezzo.toByteData(format: ui.ImageByteFormat.png);
    pezzo.dispose();
    return png?.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  }

  /// Strisce cambiate rispetto all'ultima copia: per ogni fascia di 32 righe il tratto fra la
  /// prima e l'ultima colonna diversa; fasce vicine unite. Se cambia quasi tutto, tutto.
  static List<Rect> _cambiate(Uint32List prima, Uint32List ora, int w, int h) {
    const fascia = 32;
    final fasce = <List<int>?>[];
    for (var y0 = 0; y0 < h; y0 += fascia) {
      var minX = w, maxX = -1;
      final y1 = math.min(h, y0 + fascia);
      for (var y = y0; y < y1; y++) {
        final base = y * w;
        var a = 0;
        while (a < w && prima[base + a] == ora[base + a]) {
          a++;
        }
        if (a == w) continue;
        var z = w - 1;
        while (z > a && prima[base + z] == ora[base + z]) {
          z--;
        }
        if (a < minX) minX = a;
        if (z > maxX) maxX = z;
      }
      fasce.add(maxX < 0 ? null : [minX, maxX]);
    }
    final out = <Rect>[];
    var i = 0;
    while (i < fasce.length) {
      if (fasce[i] == null) {
        i++;
        continue;
      }
      var minX = fasce[i]![0], maxX = fasce[i]![1];
      final inizio = i;
      while (i + 1 < fasce.length && fasce[i + 1] != null) {
        i++;
        minX = math.min(minX, fasce[i]![0]);
        maxX = math.max(maxX, fasce[i]![1]);
      }
      final y0 = inizio * fascia, y1 = math.min(h, (i + 1) * fascia);
      out.add(Rect.fromLTRB(minX.toDouble(), y0.toDouble(), (maxX + 1).toDouble(), y1.toDouble()));
      i++;
    }
    final area = out.fold<double>(0, (s, r) => s + r.width * r.height);
    if (out.length > 6 || area > w * h * 0.7) return [Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble())];
    return out;
  }
}
