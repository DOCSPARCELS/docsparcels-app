import 'package:flutter/material.dart';

/// Nota 567 V5: l'immagine del profilo intera, grande, in primo piano su sfondo scuro.
/// Come sul sito: si chiude toccando fuori, con la X o con il tasto indietro.
/// Si puo' anche ingrandire con due dita.
Future<void> apriZoomImmagine(BuildContext context, ImageProvider immagine) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).closeButtonLabel,
    barrierColor: Colors.black.withValues(alpha: 0.85),
    transitionDuration: const Duration(milliseconds: 150),
    pageBuilder: (contesto, _, __) => Stack(children: [
      // tocco fuori dall'immagine: chiude
      Positioned.fill(child: GestureDetector(onTap: () => Navigator.of(contesto).pop())),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: InteractiveViewer(
            maxScale: 4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image(image: immagine, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
      Positioned(
        top: MediaQuery.of(contesto).padding.top + 8,
        right: 12,
        child: Material(
          color: Colors.white.withValues(alpha: 0.12),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: MaterialLocalizations.of(contesto).closeButtonLabel,
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => Navigator.of(contesto).pop(),
          ),
        ),
      ),
    ]),
  );
}
