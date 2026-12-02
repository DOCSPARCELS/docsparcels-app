import 'package:flutter/material.dart';

import '../stile.dart';

/// Nota 434 V50 V35: pezzi comuni delle card di fatture e ritiri (liste e dettagli), come nelle
/// immagini decise: fascia grigia in alto (data, numero, stato), corpo bianco o grigio del tema.
class ColoriCard {
  /// Etichette e testi secondari
  static Color tenue(BuildContext c) => c.temaScuro ? const Color(0xFFD0D3D8) : const Color(0xFF6B6F78);

  /// «Da pagare» e importo da pagare. Nota 434 V50 V47 V4: rosso intenso #D10001 in tutti e due i temi
  /// (prima #D32F2F nel chiaro e #E57373 nello scuro, che sembrava arancione)
  static Color rosso(BuildContext c) => Stile.rosso;

  /// Nota 434 V50 V52: «Da pagare» e importo delle fatture da pagare in arancione, lo stesso della
  /// matita (Stile.matita, #F5A623), in chiaro e in scuro. L'icona PDF resta rossa (V47 V4)
  static Color daPagare(BuildContext c) => Stile.matita;

  /// «Pagata»: verde scuro nel chiaro, verde chiaro nello scuro
  static Color verde(BuildContext c) => c.temaScuro ? Stile.verde : Stile.verdePulsanti;
}

/// Card con la fascia in alto: [sinistra] (data), [centro] (numero, facoltativo), [destra] (stato).
class CardConFascia extends StatelessWidget {
  const CardConFascia({
    super.key,
    required this.sinistra,
    this.centro,
    this.destra,
    required this.corpo,
    this.onTap,
  });

  final String sinistra;
  final String? centro;
  final Widget? destra;
  final Widget corpo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colori;
    final fascia = Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(color: c.fascia, border: Border(bottom: BorderSide(color: c.bordo))),
      child: Row(children: [
        Expanded(
          child: Text(sinistra, style: TextStyle(fontSize: 14, color: ColoriCard.tenue(context))),
        ),
        if (centro != null && centro!.isNotEmpty)
          Text(centro!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.testo)),
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: destra ?? const SizedBox.shrink()),
        ),
      ]),
    );
    return Container(
      decoration: BoxDecoration(color: c.card, border: Border.all(color: c.bordo), borderRadius: Stile.angoli),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            fascia,
            Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 12), child: corpo),
          ]),
        ),
      ),
    );
  }
}

/// Riquadro semplice (le card dei dettagli senza fascia)
class RiquadroCard extends StatelessWidget {
  const RiquadroCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
            color: context.colori.card, border: Border.all(color: context.colori.bordo), borderRadius: Stile.angoli),
        child: child,
      );
}

/// Scritta dello stato nella fascia
class StatoCard extends StatelessWidget {
  const StatoCard(this.testo, {super.key, required this.colore});

  final String testo;
  final Color colore;

  @override
  Widget build(BuildContext context) => Text(testo,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.right,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colore));
}

/// Etichetta grigia piccola con sotto il valore (es. «Pagamento» / «Scadenza 30.12.26»)
class EtichettaValore extends StatelessWidget {
  const EtichettaValore(this.etichetta, this.righe, {super.key, this.grassetto = false});

  final String etichetta;

  /// La prima riga col colore del testo, le altre grigie
  final List<String> righe;
  final bool grassetto;

  @override
  Widget build(BuildContext context) {
    final visibili = righe.where((r) => r.trim().isNotEmpty).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(etichetta, style: TextStyle(fontSize: 11.5, color: ColoriCard.tenue(context))),
      for (var i = 0; i < visibili.length; i++)
        Text(visibili[i],
            style: TextStyle(
                fontSize: 13,
                height: 1.35,
                fontWeight: i == 0 && grassetto ? FontWeight.w600 : FontWeight.w400,
                color: i == 0 ? context.colori.testo : ColoriCard.tenue(context))),
    ]);
  }
}

/// Riga etichetta grigia a sinistra, valore in grassetto a destra (importi, dati del ritiro)
class RigaCard extends StatelessWidget {
  const RigaCard(this.etichetta, this.valore, {super.key, this.colore, this.grande = false, this.inizio});

  final String etichetta;
  final String valore;
  final Color? colore;

  /// Totale: un po' piu' grande
  final bool grande;

  /// Qualcosa prima del valore (es. il quadratino del vettore)
  final Widget? inizio;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: grande ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(etichetta, style: TextStyle(fontSize: 13, height: 1.35, color: ColoriCard.tenue(context))),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (inizio != null) ...[inizio!, const SizedBox(width: 6)],
              Flexible(
                child: Text(valore,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: grande ? 15 : 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: colore ?? context.colori.testo)),
              ),
            ]),
          ),
        ]),
      );
}

/// Icona generica del PDF: foglio rosso con l'angolo piegato e la scritta «PDF»
class IconaPdf extends StatelessWidget {
  const IconaPdf({super.key, this.altezza = 24});

  final double altezza;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: altezza * 0.82,
        height: altezza,
        child: CustomPaint(
          painter: _FoglioPdf(),
          child: Align(
            alignment: const Alignment(0, 0.45),
            child: Text('PDF',
                style: TextStyle(
                    fontSize: altezza * 0.26, fontWeight: FontWeight.w800, color: Colors.white, height: 1)),
          ),
        ),
      );
}

class _FoglioPdf extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final piega = s.width * 0.32;
    final foglio = Path()
      ..moveTo(0, 1.5)
      ..quadraticBezierTo(0, 0, 1.5, 0)
      ..lineTo(s.width - piega, 0)
      ..lineTo(s.width, piega)
      ..lineTo(s.width, s.height - 1.5)
      ..quadraticBezierTo(s.width, s.height, s.width - 1.5, s.height)
      ..lineTo(1.5, s.height)
      ..quadraticBezierTo(0, s.height, 0, s.height - 1.5)
      ..close();
    canvas.drawPath(foglio, Paint()..color = Stile.rosso); // nota 434 V50 V47 V4: #D10001
    final angolo = Path()
      ..moveTo(s.width - piega, 0)
      ..lineTo(s.width - piega, piega)
      ..lineTo(s.width, piega)
      ..close();
    canvas.drawPath(angolo, Paint()..color = const Color(0xFFF19C9C));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
