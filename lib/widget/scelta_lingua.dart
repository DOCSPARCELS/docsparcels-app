import 'package:flutter/material.dart';

import '../stile.dart';
import '../testi.dart';

/// Le cinque lingue su una riga, nome piccolo e sotto la bandierina (nota 373 V9-V11).
/// La stessa all'accesso e in «Il mio profilo»; la lingua scelta in grassetto, senza verde.
/// Nota 434 V50 V35: nomi piu' grandi, tutti nel colore del testo (la scelta in grassetto).
class SceltaLingua extends StatelessWidget {
  const SceltaLingua({super.key, required this.scegli});

  final ValueChanged<String> scegli;


  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Row(children: [
      for (final l in Testi.lingue)
        Expanded(
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.colori.testo,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              minimumSize: const Size(0, 36),
            ),
            onPressed: () => scegli(l),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(t.t('lingua_$l'),
                    maxLines: 1,
                    style: TextStyle(fontSize: 13, fontWeight: t.lingua == l ? FontWeight.w700 : FontWeight.w400)),
              ),
              const SizedBox(height: 6),
              Bandierina(l),
            ]),
          ),
        ),
    ]);
  }
}

/// Nota 434 V20: lingua come pillola «IT ▾» nella barra dell'ingresso; si apre l'elenco delle cinque.
class PillolaLingua extends StatelessWidget {
  const PillolaLingua({super.key, required this.scegli});

  final ValueChanged<String> scegli;

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final c = context.colori;
    return PopupMenuButton<String>(
      tooltip: t.t('lingua'),
      onSelected: scegli,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      itemBuilder: (_) => [
        for (final l in Testi.lingue)
          PopupMenuItem(
            value: l,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Bandierina(l),
              const SizedBox(width: 10),
              Text(t.t('lingua_$l'), style: TextStyle(fontWeight: t.lingua == l ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(border: Border.all(color: c.bordo), borderRadius: Stile.angoli),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(t.lingua.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: c.testo)),
          Icon(Icons.arrow_drop_down, size: 18, color: c.testo),
        ]),
      ),
    );
  }
}

/// Nota 434 V50 V36 V2: bandierina disegnata (non emoji, che su alcuni telefoni escono come quadratini).
/// Italia, Regno Unito (semplificato), Spagna, Francia, Germania.
class Bandierina extends StatelessWidget {
  const Bandierina(this.lingua, {super.key, this.larghezza = 24});

  final String lingua;
  final double larghezza;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: larghezza,
        height: larghezza * 2 / 3,
        child: CustomPaint(painter: _PittoreBandiera(lingua)),
      );
}

class _PittoreBandiera extends CustomPainter {
  _PittoreBandiera(this.lingua);

  final String lingua;

  static const _verdeIt = Color(0xFF009246);
  static const _rossoIt = Color(0xFFCE2B37);
  static const _blu = Color(0xFF002395);
  static const _rossoFr = Color(0xFFED2939);
  static const _bluUk = Color(0xFF012169);
  static const _rossoUk = Color(0xFFC8102E);
  static const _rossoEs = Color(0xFFAA151B);
  static const _gialloEs = Color(0xFFF1BF00);
  static const _rossoDe = Color(0xFFDD0000);
  static const _oroDe = Color(0xFFFFCE00);

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint();
    void rett(double x, double y, double w, double h, Color c) => canvas.drawRect(Rect.fromLTWH(x, y, w, h), p..color = c);
    final w = s.width, h = s.height;
    switch (lingua) {
      case 'it':
      case 'fr':
        final colori = lingua == 'it'
            ? [_verdeIt, Colors.white, _rossoIt]
            : [_blu, Colors.white, _rossoFr];
        for (var i = 0; i < 3; i++) {
          rett(w * i / 3, 0, w / 3 + 0.5, h, colori[i]);
        }
      case 'de':
        final colori = [Colors.black, _rossoDe, _oroDe];
        for (var i = 0; i < 3; i++) {
          rett(0, h * i / 3, w, h / 3 + 0.5, colori[i]);
        }
      case 'es':
        rett(0, 0, w, h, _rossoEs);
        rett(0, h / 4, w, h / 2, _gialloEs);
      case 'en':
        rett(0, 0, w, h, _bluUk);
        canvas.save();
        canvas.clipRect(Offset.zero & s);
        final croce = Paint();
        // diagonali bianche e, sopra, rosse sottili
        for (final (colore, spessore) in [(Colors.white, h / 5), (_rossoUk, h / 15)]) {
          croce
            ..color = colore
            ..strokeWidth = spessore;
          canvas.drawLine(Offset.zero, Offset(w, h), croce);
          canvas.drawLine(Offset(0, h), Offset(w, 0), croce);
        }
        canvas.restore();
        // croce bianca e croce rossa
        rett(w / 2 - h / 6, 0, h / 3, h, Colors.white);
        rett(0, h / 2 - h / 6, w, h / 3, Colors.white);
        rett(w / 2 - h / 10, 0, h / 5, h, _rossoUk);
        rett(0, h / 2 - h / 10, w, h / 5, _rossoUk);
      default:
        rett(0, 0, w, h, Colors.grey);
    }
    // bordo sottile, per le bandiere chiare sul fondo bianco
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5
          ..color = Colors.black.withValues(alpha: 0.15));
  }

  @override
  bool shouldRepaint(_PittoreBandiera vecchio) => vecchio.lingua != lingua;
}
