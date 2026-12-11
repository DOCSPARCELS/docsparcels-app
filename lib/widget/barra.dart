import 'package:flutter/material.dart';

import '../stile.dart';

/// Logo di Doc's & Parcels (nota 373 V3): nel tema chiaro com'e'. Nel tema scuro (nota 434 V20,
/// prova B della V15) la versione chiara: «DOC'S &» bianco e «PARCELS» rosso acceso, senza riquadro.
class LogoApp extends StatelessWidget {
  const LogoApp({super.key, this.altezza = 38});

  final double altezza;

  @override
  Widget build(BuildContext context) => Image.asset(
        context.temaScuro ? 'assets/immagini/logo_scuro.png' : 'assets/immagini/logo.png',
        height: altezza,
        semanticLabel: "Doc's & Parcels",
      );
}

/// Barra col logo, sotto la barra blu della cornice (nota 434 V20).
/// - Home e ingresso (senza [titolo]): logo a sinistra, a destra le [azioni] (campanella, tema...).
/// - Tutte le altre (nota 373 V8): freccia indietro, titolo, logo a destra (32 punti, nota 434 V20);
///   toccando il logo si torna sempre alla pagina principale.
PreferredSizeWidget barraApp(BuildContext context,
    {String? titolo, String? prefisso, List<Widget>? azioni, PreferredSizeWidget? sotto, Widget? inizio, Color? fondo,
    double? larghezzaInizio, bool intero = false}) {
  if (titolo == null) {
    return AppBar(
      toolbarHeight: 64,
      centerTitle: false,
      backgroundColor: fondo,
      automaticallyImplyLeading: false,
      leading: inizio,
      leadingWidth: larghezzaInizio,
      titleSpacing: inizio == null ? 14 : 0,
      title: const LogoApp(altezza: 40),
      actions: [...?azioni, const SizedBox(width: 8)],
      bottom: sotto,
    );
  }
  return AppBar(
    toolbarHeight: 64,
    centerTitle: false,
    titleSpacing: 0,
    leading: inizio,
    title: _titoloBarra(
        Text.rich(
            TextSpan(children: [
              // nota 373 V23: es. «MOS» in grigio leggero, cosi' risalta il numero
              if (prefisso != null) TextSpan(text: '$prefisso ', style: TextStyle(color: context.colori.grigioLeggero)),
              TextSpan(text: titolo),
            ]),
            maxLines: 1,
            overflow: intero ? TextOverflow.visible : TextOverflow.ellipsis,
            // Nota 434 V50 V36: titolo verde, come in tutte le immagini decise
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Stile.verdeTesto)),
        intero),
    actions: [
      ...?azioni,
      Padding(
        padding: const EdgeInsets.only(right: 12, left: 4),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
          child: const LogoApp(altezza: 32),
        ),
      ),
    ],
    bottom: sotto,
  );
}

/// Nota 530: [intero] = il titolo non si taglia mai («Spedizione 555 7931»): se non c'e' posto
/// (telefono stretto, lente e logo a destra) diventa un po' piu' piccolo
Widget _titoloBarra(Widget testo, bool intero) =>
    intero ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: testo) : testo;
