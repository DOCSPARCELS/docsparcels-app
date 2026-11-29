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
