import 'package:flutter/material.dart';

import '../stile.dart';

/// Logo di Doc's & Parcels (nota 373 V3): nel tema chiaro com'e'. Nel tema scuro (nota 434 V20,
/// prova B della V15) la versione chiara: «DOC'S &» bianco e «PARCELS» rosso acceso, senza riquadro.
class LogoApp extends StatelessWidget {
  const LogoApp({super.key, this.altezza = 38, this.suBlu = false});

  final double altezza;

  /// Sulla fascia blu sempre la versione chiara, anche nel tema chiaro
  final bool suBlu;

  @override
  Widget build(BuildContext context) => Image.asset(
        context.temaScuro || suBlu ? 'assets/immagini/logo_scuro.png' : 'assets/immagini/logo.png',
        height: altezza,
        semanticLabel: "Doc's & Parcels",
      );
}

/// Nota 623: toccando il logo la home torna anche in cima (la ascolta SchermataProfilo)
final tornaInCima = ValueNotifier<int>(0);

/// Barra col logo, sotto la barra blu della cornice (nota 434 V20).
/// - Home e ingresso (senza [titolo]): logo a sinistra, a destra le [azioni] (campanella, tema...).
/// - Tutte le altre (nota 373 V8): freccia indietro, titolo, logo a destra (32 punti, nota 434 V20);
///   toccando il logo si torna sempre alla pagina principale.
/// - Con [blu] (note 641 e 645, Assistente e Ritiri dello staff): fascia blu, freccia bianca e logo chiaro.
PreferredSizeWidget barraApp(BuildContext context,
    {String? titolo, String? prefisso, List<Widget>? azioni, PreferredSizeWidget? sotto, Widget? inizio, Color? fondo,
    double? larghezzaInizio, bool blu = false}) {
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
    backgroundColor: blu ? Stile.blu : null,
    foregroundColor: blu ? Colors.white : null,
    shape: blu ? const Border() : null,
    titleSpacing: 0,
    leading: inizio,
    title: Text.rich(
        TextSpan(children: [
          // nota 373 V23: es. «MOS» in grigio leggero, cosi' risalta il numero
          if (prefisso != null) TextSpan(text: '$prefisso ', style: TextStyle(color: context.colori.grigioLeggero)),
          TextSpan(text: titolo),
        ]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // Nota 434 V50 V36: titolo verde, come in tutte le immagini decise
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: blu ? Stile.verde : Stile.verdeTesto)),
    actions: [
      ...?azioni,
      Padding(
        padding: const EdgeInsets.only(right: 12, left: 4),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Navigator.of(context).popUntil((r) => r.isFirst);
            tornaInCima.value++;
          },
          child: LogoApp(altezza: 32, suBlu: blu),
        ),
      ),
    ],
    bottom: sotto,
  );
}
