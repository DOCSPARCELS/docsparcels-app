import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show Factory, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../servizi/misura.dart';
import '../stile.dart';
import '../testi.dart';
import 'pulsanti.dart';

typedef MisureScatola = ({int lunghezza, int larghezza, int altezza});

/// Nota 643: apre la fotocamera per misurare la scatola. null = chiusa senza misure.
Future<MisureScatola?> misuraScatola(BuildContext context) =>
    Navigator.of(context).push<MisureScatola>(MaterialPageRoute(builder: (_) => const SchermataMisuraScatola()));

/// «Misura» accanto al collo. Dove il telefono non puo' misurare non compare.
class PulsanteMisura extends StatelessWidget {
  const PulsanteMisura({super.key, required this.onMisure});

  final ValueChanged<MisureScatola> onMisure;

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: MisuraScatola.stato(),
        builder: (context, s) => s.data?.disponibile != true
            ? const SizedBox.shrink()
            : TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Stile.verdeTesto,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w600),
                ),
                icon: const Icon(Symbols.straighten, size: 20),
                label: Text(Testi.di(context).t('misura')),
                onPressed: () async {
                  final m = await misuraScatola(context);
                  if (m != null) onMisure(m);
                },
              ),
      );
}

class SchermataMisuraScatola extends StatefulWidget {
  const SchermataMisuraScatola({super.key, @visibleForTesting this.vistaFinta});

  /// Nei test al posto della fotocamera: riceve la funzione a cui mandare i punti, come fa il telefono
  final Widget Function(void Function(Map<String, dynamic>) punti)? vistaFinta;

  @override
  State<SchermataMisuraScatola> createState() => _SchermataMisuraScatolaState();
}

class _SchermataMisuraScatolaState extends State<SchermataMisuraScatola> with WidgetsBindingObserver {
  MethodChannel? _vista;
  bool _lidar = false;
  bool _pronta = false;
  bool _installa = false;

  /// La fotocamera ha capito dove sono le superfici: si possono toccare gli angoli
  bool _segue = false;
  String? _errore;
  String? _avviso;
  Timer? _tempoAvviso;

  /// Punti toccati nel mondo (metri) e dove si vedono ora sullo schermo (null = fuori dall'inquadratura)
  List<List<double>> _punti = [];
  List<Offset?> _schermo = [];
  MisureScatola? _misure;
  final _campi = [TextEditingController(), TextEditingController(), TextEditingController()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.vistaFinta != null) {
      _pronta = true;
      return;
    }
    MisuraScatola.stato().then((s) {
      if (mounted) setState(() => _lidar = s.lidar);
    });
    _prepara();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tempoAvviso?.cancel();
    _vista?.setMethodCallHandler(null);
    for (final c in _campi) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _installa ? _prepara() : _vista?.invokeMethod('riprendi').catchError((_) => null);
    } else if (state == AppLifecycleState.paused) {
      _vista?.invokeMethod('pausa').catchError((_) => null);
    }
  }

  Future<void> _prepara() async {
    final esito = await MisuraScatola.prepara();
    if (!mounted) return;
    setState(() {
      _installa = esito == 'installa';
      _pronta = esito == 'ok';
      _errore = switch (esito) {
        'ok' || 'installa' => null,
        'permesso' => 'fotocamera_negata',
        _ => 'misura_non_riuscita',
      };
    });
  }

  void _vistaCreata(int id) {
    final canale = MethodChannel('${MisuraScatola.tipoVista}_$id');
    canale.setMethodCallHandler((c) async {
      if (!mounted) return;
      if (c.method == 'punti') _arrivati((c.arguments as Map).cast<String, dynamic>());
      if (c.method == 'errore') setState(() => _errore = c.arguments == 'permesso' ? 'fotocamera_negata' : 'misura_non_riuscita');
    });
    _vista = canale;
  }

  /// A ogni fotogramma: {segue, mondo: [x,y,z,…], schermo: [x,y,visibile,…]}
  void _arrivati(Map<String, dynamic> d) {
    List<double> numeri(dynamic v) => [for (final n in (v as List? ?? const [])) (n as num).toDouble()];
    final mondo = numeri(d['mondo']), schermo = numeri(d['schermo']);
    final punti = [for (var i = 0; i + 2 < mondo.length; i += 3) mondo.sublist(i, i + 3)];
    final nuovi = punti.length != _punti.length;
    setState(() {
      _segue = d['segue'] == true;
      _punti = punti;
      _schermo = [
        for (var i = 0; i + 2 < schermo.length; i += 3) schermo[i + 2] > 0 ? Offset(schermo[i], schermo[i + 1]) : null
      ];
    });
    if (nuovi && punti.length == 4) _calcola();
  }

  void _calcola() {
    final m = MisuraScatola.misure(_punti);
    if (m == null) {
      _rifai();
      _mostraAvviso('misura_angoli_no');
      return;
    }
    setState(() {
      _misure = m;
      for (final (i, v) in [m.lunghezza, m.larghezza, m.altezza].indexed) {
        _campi[i].text = '$v';
      }
    });
  }

  void _mostraAvviso(String chiave) {
    _tempoAvviso?.cancel();
    setState(() => _avviso = chiave);
    _tempoAvviso = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _avviso = null);
    });
  }

  Future<void> _tocca(Offset p) async {
    if (_misure != null || _punti.length >= 4 || _vista == null) return;
    bool? preso;
    try {
      preso = await _vista!.invokeMethod<bool>('tocca', {'x': p.dx, 'y': p.dy});
    } catch (_) {}
    if (!mounted) return;
    if (preso == true) {
      HapticFeedback.selectionClick();
      setState(() => _avviso = null);
    } else {
      _mostraAvviso('misura_muovi');
    }
  }

  void _rifai() {
    _vista?.invokeMethod('azzera').catchError((_) => null);
    setState(() {
      _misure = null;
      _punti = [];
      _schermo = [];
    });
  }

  void _usa() {
    final v = [for (final c in _campi) int.tryParse(c.text.trim()) ?? 0];
    if (v.any((n) => n <= 0 || n > MisuraScatola.massimoCm)) return _mostraAvviso('misura_correggi');
    Navigator.of(context).pop((lunghezza: v[0], larghezza: v[1], altezza: v[2]));
  }

  Widget _fotocamera() {
    if (widget.vistaFinta != null) return widget.vistaFinta!(_arrivati);
    if (!_pronta) return const SizedBox.expand();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return UiKitView(viewType: MisuraScatola.tipoVista, onPlatformViewCreated: _vistaCreata);
    }
    // su Android la vista 3D va composta dal sistema (hybrid composition), altrimenti resta nera
    return PlatformViewLink(
      viewType: MisuraScatola.tipoVista,
      surfaceFactory: (_, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      ),
      onCreatePlatformView: (p) => PlatformViewsService.initExpensiveAndroidView(
        id: p.id,
        viewType: MisuraScatola.tipoVista,
        layoutDirection: TextDirection.ltr,
        onFocus: () => p.onFocusChanged(true),
      )
        ..addOnPlatformViewCreatedListener(p.onPlatformViewCreated)
        ..addOnPlatformViewCreatedListener(_vistaCreata)
        ..create(),
    );
  }

  Widget _suggerimento(Testi t) {
    final chiave = _errore ??
        _avviso ??
        (_installa
            ? 'misura_installa'
            : !_segue
                ? 'misura_muovi'
                : 'misura_inquadra');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(color: Color(0x8C000000), borderRadius: Stile.angoli),
      child: Text(
        [t.t(chiave), if (chiave == 'misura_inquadra') '${math.min(_punti.length + 1, 4)} / 4'].join('\n'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35),
      ),
    );
  }

  Widget _pannello(Testi t) => Material(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.t('misura_trovate'),
                style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final (i, nome) in const ['misura_lunghezza', 'misura_larghezza', 'misura_altezza'].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.t(nome), style: const TextStyle(fontSize: 11, color: Color(0xFF888888))),
                    TextField(
                      key: ValueKey(nome),
                      controller: _campi[i],
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      cursorColor: const Color(0xFF2E7D32),
                      style: const TextStyle(color: Stile.blu, fontSize: 22, fontWeight: FontWeight.w700),
                      decoration: const InputDecoration(
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 6),
                        border: _riga,
                        enabledBorder: _riga,
                        focusedBorder: _riga,
                      ),
                    ),
                  ]),
                ),
              ],
              const SizedBox(width: 10),
              const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text('cm', style: TextStyle(color: Stile.blu, fontSize: 16, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  flex: 3,
                  child: PulsanteInRilievo(
                      onPressed: _usa, padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: FittedBox(child: Text(t.t('misura_usa'))))),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: const Color(0xFF2E7D32),
                      side: const BorderSide(color: Color(0xFF2E7D32))),
                  onPressed: _rifai,
                  child: Text(t.t('misura_rifai')),
                ),
              ),
            ]),
          ]),
        ),
      );

  static const _riga = UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF2E7D32), width: 3));

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: Stack(fit: StackFit.expand, children: [
        _fotocamera(),
        GestureDetector(
          key: const ValueKey('misura_tocco'),
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tocca(d.localPosition),
          child: CustomPaint(
            painter: DisegnoMisura(punti: _punti, schermo: _schermo, finita: _misure != null),
            size: Size.infinite,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Column(children: [
            Container(
              color: const Color(0xBF16163F),
              height: 56,
              padding: const EdgeInsets.only(left: 4, right: 16),
              child: Row(children: [
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: Text(t.t('misura_titolo'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Stile.verde, fontSize: 19, fontWeight: FontWeight.w600)),
                ),
                if (_lidar) const Text('LiDAR', style: TextStyle(color: Color(0xFFC8C8C8), fontSize: 12)),
              ]),
            ),
            if (_misure == null || _avviso != null || _errore != null)
              Padding(padding: const EdgeInsets.fromLTRB(30, 30, 30, 0), child: _suggerimento(t)),
            if (_misure == null && _punti.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white, side: const BorderSide(color: Colors.white), minimumSize: const Size(110, 40)),
                  onPressed: _rifai,
                  child: Text(t.t('misura_rifai')),
                ),
              ),
          ]),
        ),
        if (_misure != null) Positioned(left: 0, right: 0, bottom: 0, child: _pannello(t)),
      ]),
    );
  }
}

/// Punti bianchi col bordo verde sugli angoli, spigoli gialli tratteggiati con la misura in un'etichetta blu
class DisegnoMisura extends CustomPainter {
  DisegnoMisura({required this.punti, required this.schermo, required this.finita});

  final List<List<double>> punti;
  final List<Offset?> schermo;
  final bool finita;

  @override
  void paint(Canvas canvas, Size size) {
    final s = finita ? MisuraScatola.spigoli(punti) : null;
    if (s != null && schermo.length == 4) {
      for (final j in [s.alto, ...s.base]) {
        final a = schermo[s.comune], b = schermo[j];
        if (a == null || b == null) continue;
        _tratteggio(canvas, a, b);
        _etichetta(canvas, Offset.lerp(a, b, 0.5)!, '${math.max(1, (MisuraScatola.distanza(punti[s.comune], punti[j]) * 100).round())} cm');
      }
    }
    for (final p in schermo.whereType<Offset>()) {
      canvas.drawCircle(p, 8, Paint()..color = Colors.white);
      canvas.drawCircle(
          p, 8, Paint()..color = const Color(0xFF2E7D32)..style = PaintingStyle.stroke..strokeWidth = 4);
    }
  }

  void _tratteggio(Canvas canvas, Offset a, Offset b) {
    final penna = Paint()..color = const Color(0xFFF8EC2E)..strokeWidth = 3;
    final lungo = (b - a).distance;
    if (lungo < 1 || lungo > 10000) return;
    final passo = (b - a) / lungo;
    for (var d = 0.0; d < lungo; d += 12) {
      canvas.drawLine(a + passo * d, a + passo * math.min(d + 7, lungo), penna);
    }
  }

  void _etichetta(Canvas canvas, Offset centro, String testo) {
    final t = TextPainter(
      text: TextSpan(
          text: testo,
          style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: centro, width: t.width + 14, height: 24), const Radius.circular(2)),
        Paint()..color = Stile.blu);
    t.paint(canvas, centro - Offset(t.width / 2, t.height / 2));
    t.dispose();
  }

  @override
  bool shouldRepaint(DisegnoMisura prima) => true;
}
