import 'package:flutter/material.dart';

import '../stile.dart';
import 'spunta_consenso.dart';

/// Nota 434 V29: quando si preme Calcola, Avanti o Spedisci e manca un campo, la pagina torna da
/// sola al primo campo segnato (bordo rosso o errore) e lo mostra. Vale per tutte le schermate:
/// cerca nella pagina, nell'ordine in cui i campi compaiono, il primo segnato.
void mostraPrimoMancante(BuildContext context) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    Element? trovato;
    bool rosso(InputBorder? b) => b is OutlineInputBorder && b.borderSide.color == Stile.rosso;
    void cerca(Element e) {
      if (trovato != null) return;
      final w = e.widget;
      if ((w is InputDecorator && (w.decoration.errorText != null || rosso(w.decoration.enabledBorder))) ||
          (w is SpuntaConsenso && w.errore)) {
        trovato = e;
        return;
      }
      e.visitChildElements(cerca);
    }

    (context as Element).visitChildElements(cerca);
    final campo = trovato;
    if (campo == null) return;
    Scrollable.ensureVisible(campo, duration: const Duration(milliseconds: 400), curve: Curves.easeOut, alignment: 0.2);
  });
}


/// Nota 434 V31: campo bloccato finche' non si fa prima un'altra scelta (es. l'imballaggio prima di
/// Documenti o Merce). Toccandolo compare [avviso] e la pagina va da sola alla scelta da fare ([vai]).
class CampoBloccato extends StatelessWidget {
  const CampoBloccato({super.key, required this.bloccato, required this.avviso, required this.vai, required this.child});

  final bool bloccato;
  final String avviso;
  final GlobalKey vai;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!bloccato) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(avviso, textAlign: TextAlign.center)));
        final destinazione = vai.currentContext;
        if (destinazione != null) {
          Scrollable.ensureVisible(destinazione,
              duration: const Duration(milliseconds: 400), curve: Curves.easeOut, alignment: 0.2);
        }
      },
      child: AbsorbPointer(child: Opacity(opacity: 0.5, child: child)),
    );
  }
}
