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

/// Note 643 e 658: apre la fotocamera per misurare la scatola. null = chiusa senza misure.
Future<MisureScatola?> misuraScatola(BuildContext context) =>
    Navigator.of(context).push<MisureScatola>(MaterialPageRoute(builder: (_) => const SchermataMisuraScatola()));

/// «Misura» accanto al collo. Dove il telefono non puo' misurare il pulsante e' grigio e, toccato, lo dice.
class PulsanteMisura extends StatelessWidget {
  const PulsanteMisura({super.key, required this.onMisure});

  final ValueChanged<MisureScatola> onMisure;

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: MisuraScatola.stato(),
        builder: (context, s) {
          final puo = s.data?.disponibile;
          if (puo == null) return const SizedBox.shrink();
          return TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: puo ? Stile.verdeTesto : context.colori.grigioLeggero,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 15, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Symbols.straighten, size: 20),
            label: Text(Testi.di(context).t('misura')),
            onPressed: () async {
              if (!puo) {
                ScaffoldMessenger.of(context)
                  ..clearSnackBars()
                  ..showSnackBar(SnackBar(content: Text(Testi.di(context).t('misura_non_supportata'))));
                return;
              }
              final m = await misuraScatola(context);
              if (m != null) onMisure(m);
            },
          );
        },
      );
}

class SchermataMisuraScatola extends StatefulWidget {
  const SchermataMisuraScatola({super.key, @visibleForTesting this.vistaFinta});

  /// Nei test al posto della fotocamera: riceve la funzione a cui mandare i fotogrammi, come fa il telefono
  final Widget Function(void Function(Map<String, dynamic>) fotogramma)? vistaFinta;

  @override
  State<SchermataMisuraScatola> createState() => _SchermataMisuraScatolaState();
}

class _SchermataMisuraScatolaState extends State<SchermataMisuraScatola> with WidgetsBindingObserver {
  MethodChannel? _vista;
  bool _lidar = false;
  bool _pronta = false;
  bool _installa = false;

  String? _errore;
  String? _avviso;
  Timer? _tempoAvviso;

  /// Dopo un po' che la fotocamera non trova un piano: si propone di scrivere le misure
  Timer? _tempoFermo;
  bool _fermo = false;

  FotogrammaMisura? _fotogramma;

  /// Angoli segnati nel mondo (metri), dove cade ora il mirino, e perche' li' non si puo' segnare
  List<List<double>> _punti = [];
  List<double>? _mira;
  String? _perche;

  /// Il pannello con le misure: trovate, o da scrivere a mano
  bool _pannelloAperto = false;
  bool _aMano = false;
  final _campi = [TextEditingController(), TextEditingController(), TextEditingController()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _aspetta();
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
    _tempoFermo?.cancel();
    _vista?.setMethodCallHandler(null);
    for (final c in _campi) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_installa) {
        _prepara();
      } else {
        // la fotocamera riparte da capo: gli angoli segnati prima non valgono piu'
        if (!_pannelloAperto) _rifai();
        _vista?.invokeMethod('riprendi').catchError((_) => null);
      }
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
        'permesso' => 'misura_fotocamera',
        _ => 'misura_non_riuscita',
      };
    });
  }

  void _vistaCreata(int id) {
    final canale = MethodChannel('${MisuraScatola.tipoVista}_$id');
    canale.setMethodCallHandler((c) async {
      if (!mounted) return;
      if (c.method == 'fotogramma') _arrivato((c.arguments as Map).cast<String, dynamic>());
      if (c.method == 'errore') setState(() => _errore = c.arguments == 'permesso' ? 'misura_fotocamera' : 'misura_non_riuscita');
    });
    _vista = canale;
  }

  void _aspetta() => _tempoFermo ??= Timer(const Duration(seconds: 20), () {
        if (mounted) setState(() => _fermo = true);
      });

  void _arrivato(Map<String, dynamic> d) {
    if (_pannelloAperto && _aMano) return;
    final f = FotogrammaMisura(d);
    setState(() {
      _fotogramma = f;
      if (_pannelloAperto) return;
      final m = MisuraScatola.mirino(_punti, f);
      final prima = _mira, ora = m.punto;
      // la mano trema: finche' il mirino resta li' vicino il punto si muove piano
      _mira = prima != null && ora != null && MisuraScatola.distanza(prima, ora) < 0.02
          ? [for (var k = 0; k < 3; k++) prima[k] + (ora[k] - prima[k]) * 0.4]
          : ora;
      _perche = m.perche;
    });
    if (_perche == 'misura_muovi') return _aspetta();
    _tempoFermo?.cancel();
    _tempoFermo = null;
    _fermo = false;
  }

  void _mostraAvviso(String chiave) {
    _tempoAvviso?.cancel();
    setState(() => _avviso = chiave);
    _tempoAvviso = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _avviso = null);
    });
  }

  /// «+» (o un tocco sulla fotocamera): segna l'angolo sotto il mirino
  void _segna() {
    if (_pannelloAperto || _errore != null || !_pronta) return;
    final p = _mira;
    if (p == null || _perche != null) {
      HapticFeedback.heavyImpact();
      return _mostraAvviso(_perche ?? 'misura_muovi');
    }
    HapticFeedback.selectionClick();
    setState(() {
      _avviso = null;
      _punti = [..._punti, p];
      _mira = null;
    });
    if (_punti.length == 4) _calcola();
  }

  void _calcola() {
    final m = MisuraScatola.misure(_punti);
    if (m == null) {
      _rifai();
      return _mostraAvviso('misura_correggi');
    }
    setState(() {
      _pannelloAperto = true;
      _aMano = false;
      for (final (i, v) in [m.lunghezza, m.larghezza, m.altezza].indexed) {
        _campi[i].text = '$v';
      }
    });
  }

  void _indietro() => setState(() {
        _punti = _punti.sublist(0, _punti.length - 1);
        _mira = null;
        _avviso = null;
      });

  void _rifai() => setState(() {
        _pannelloAperto = false;
        _aMano = false;
        _punti = [];
        _mira = null;
        _avviso = null;
      });

  void _scrivi() => setState(() {
        _pannelloAperto = true;
        _aMano = true;
        _avviso = null;
        for (final c in _campi) {
          c.clear();
        }
      });

  void _usa() {
    final v = [for (final c in _campi) int.tryParse(c.text.trim()) ?? 0];
    if (v.any((n) => n <= 0 || n > MisuraScatola.massimoCm)) return _mostraAvviso('misura_correggi');
    Navigator.of(context).pop((lunghezza: v[0], larghezza: v[1], altezza: v[2]));
  }

  Widget _fotocamera() {
    if (widget.vistaFinta != null) return widget.vistaFinta!(_arrivato);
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
    final passo = 'misura_passo${math.min(_punti.length + 1, 4)}';
    final chiave = _errore ??
        _avviso ??
        (_installa
            ? 'misura_installa'
            : _fermo
                ? 'misura_non_riesco'
                : _perche == 'misura_spostati' || (_perche == null && _fotogramma != null)
                    ? passo
                    : _perche ?? 'misura_muovi');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(color: Color(0x8C000000), borderRadius: Stile.angoli),
      child: Text(
        [if (chiave == passo) '${math.min(_punti.length + 1, 4)} / 4', t.t(chiave)].join('\n'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.35),
      ),
    );
  }

  /// In basso, come nell'app Misure: togli l'ultimo angolo, «+», scrivi a mano
  Widget _comandi(Testi t) {
    final puo = _mira != null && _perche == null;
    Widget tondo(IconData icona, String nome, VoidCallback? onTap) => IconButton(
          tooltip: nome,
          style: IconButton.styleFrom(
              backgroundColor: const Color(0x8C000000),
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white38,
              minimumSize: const Size(50, 50)),
          icon: Icon(icona, size: 24),
          onPressed: onTap,
        );
    return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      tondo(Symbols.undo, t.t('misura_indietro'), _punti.isEmpty ? null : _indietro),
      Semantics(
        button: true,
        label: t.t('misura_segna'),
        child: GestureDetector(
          key: const ValueKey('misura_piu'),
          onTap: _segna,
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: puo ? Stile.verdePulsanti : const Color(0x99777777),
                border: Border.all(color: Colors.white, width: 4)),
            child: const Icon(Symbols.add, color: Colors.white, size: 40, weight: 600),
          ),
        ),
      ),
      tondo(Symbols.keyboard, t.t('misura_scrivi'), _scrivi),
    ]);
  }

  Widget _pannello(Testi t) => Material(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.t(_aMano ? 'misura_scrivi' : 'misura_trovate'),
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
                  child: FittedBox(child: Text(t.t(_aMano ? 'misura_torna' : 'misura_rifai'))),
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
          onTap: _segna,
          child: CustomPaint(
            painter: DisegnoMisura(
                punti: _punti,
                mira: _pannelloAperto ? null : _mira,
                fotogramma: _fotogramma,
                mirino: !_pannelloAperto && _errore == null && _pronta,
                buono: _mira != null && _perche == null),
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
              height: 56 + MediaQuery.paddingOf(context).top,
              padding: EdgeInsets.only(left: 4, right: 16, top: MediaQuery.paddingOf(context).top),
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
            if (!_pannelloAperto || _avviso != null)
              Padding(padding: const EdgeInsets.fromLTRB(30, 20, 30, 0), child: _suggerimento(t)),
          ]),
        ),
        if (!_pannelloAperto)
          Positioned(left: 0, right: 0, bottom: 24 + MediaQuery.paddingOf(context).bottom, child: _comandi(t)),
        if (_pannelloAperto) Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: _pannello(t))),
      ]),
    );
  }
}

/// Mirino al centro, punti bianchi col bordo verde sugli angoli segnati, spigoli gialli con la misura in
/// un'etichetta blu; l'ultimo, tratteggiato, segue il mirino
class DisegnoMisura extends CustomPainter {
  DisegnoMisura({required this.punti, this.mira, this.fotogramma, required this.mirino, required this.buono});

  final List<List<double>> punti;
  final List<double>? mira;
  final FotogrammaMisura? fotogramma;
  final bool mirino, buono;

  @override
  void paint(Canvas canvas, Size size) {
    final f = fotogramma;
    if (f != null) {
      final tutti = [...punti, if (mira != null) mira!];
      final schermo = [for (final p in tutti) f.sulloSchermo(p, size)];
      for (var i = 1; i < tutti.length; i++) {
        final a = schermo[i - 1], b = schermo[i];
        if (a == null || b == null) continue;
        if (i < punti.length) {
          canvas.drawLine(a, b, Paint()..color = const Color(0xFFF8EC2E)..strokeWidth = 3);
        } else {
          _tratteggio(canvas, a, b);
        }
        // la misura di adesso sta un po' sopra la linea, per non coprire il mirino sulle scatole piccole
        _etichetta(canvas, Offset.lerp(a, b, 0.5)! - Offset(0, i < punti.length ? 0 : 34),
            '${MisuraScatola.centimetri(MisuraScatola.distanza(tutti[i - 1], tutti[i]))} cm');
      }
      for (final p in schermo.take(punti.length).whereType<Offset>()) {
        canvas.drawCircle(p, 6, Paint()..color = Colors.white);
        canvas.drawCircle(
            p, 6, Paint()..color = const Color(0xFF2E7D32)..style = PaintingStyle.stroke..strokeWidth = 3);
      }
    }
    if (!mirino) return;
    final centro = size.center(Offset.zero);
    final colore = buono ? Colors.white : Colors.white54;
    for (final (largo, c) in [(4.0, Colors.black38), (2.0, colore)]) {
      canvas.drawCircle(centro, 24, Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = largo);
    }
    canvas.drawCircle(centro, 3.5, Paint()..color = Colors.black38);
    canvas.drawCircle(centro, 2.5, Paint()..color = colore);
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
