import 'package:flutter/material.dart';

import '../servizi/tema.dart';
import '../stile.dart';
import '../testi.dart';

/// Scelta del tema: Chiaro, Scuro, Automatico, tre voci della stessa larghezza (nota 373 V6).
/// Nota 373 V11: senza riquadro, solo icona ed etichetta (sole, luna, cerchio meta' e meta');
/// la scelta attiva e' in grassetto e a colore pieno, le altre in grigio.
/// La stessa in «Il mio profilo» → «Aspetto» e nella schermata di accesso.
class SceltaTema extends StatelessWidget {
  const SceltaTema({super.key, this.iconeColorate = false});

  /// Nota 434 V2 (solo nel Profilo): sole sempre arancione, luna scura col tema chiaro
  /// e chiara col tema scuro, icone piene per riconoscerle subito. La scritta resta com'era.
  final bool iconeColorate;

  static const _arancione = Color(0xFFFF9800);

  static const _lunaScura = Color(0xFF37474F);
  static const _lunaChiara = Color(0xFFFFF59D);

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final c = context.colori;
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaApp.scelta,
      builder: (_, modo, __) => Row(children: [
        for (final (valore, icona, testo) in [
          (ThemeMode.light, Icons.light_mode_outlined, t.t('tema_chiaro')),
          (ThemeMode.dark, Icons.dark_mode_outlined, t.t('tema_scuro')),
          (ThemeMode.system, Icons.contrast, t.t('tema_automatico')),
        ])
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                // Nota 434 V50 V35: nel profilo le scritte tutte nel colore del testo, la scelta in grassetto
                foregroundColor: modo == valore || iconeColorate ? c.testo : Stile.grigio,
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => TemaApp.imposta(valore),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                Icon(
                  iconeColorate && valore == ThemeMode.light
                      ? Icons.light_mode
                      : iconeColorate && valore == ThemeMode.dark
                          ? Icons.dark_mode
                          : icona,
                  size: 20,
                  color: !iconeColorate
                      ? null
                      : valore == ThemeMode.light
                          ? _arancione
                          : valore == ThemeMode.dark
                              ? (context.temaScuro ? _lunaChiara : _lunaScura)
                              : null,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(testo,
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: iconeColorate ? 13 : null,
                            fontWeight: modo == valore ? FontWeight.w700 : (iconeColorate ? FontWeight.w400 : FontWeight.w500))),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Nota 434 V20: interruttore piccolo sole | luna nelle barre della home e dell'ingresso
/// (proposta V10-V19). Sole arancione, luna scura col tema chiaro e chiara col tema scuro;
/// il riquadro della scelta attiva ha il fondo della pagina.
class InterruttoreTema extends StatelessWidget {
  const InterruttoreTema({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colori;
    final scuro = context.temaScuro;
    Widget lato(bool perScuro, Widget icona) => InkWell(
          onTap: () => TemaApp.imposta(perScuro ? ThemeMode.dark : ThemeMode.light),
          child: Container(
            width: 34,
            height: 32,
            color: perScuro == scuro ? c.fondo : Colors.transparent,
            alignment: Alignment.center,
            child: icona,
          ),
        );
    return Container(
      decoration: BoxDecoration(border: Border.all(color: c.bordo), borderRadius: Stile.angoli),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        lato(false, const Icon(Icons.light_mode, size: 18, color: SceltaTema._arancione)),
        lato(true, Icon(Icons.dark_mode, size: 18, color: scuro ? SceltaTema._lunaChiara : SceltaTema._lunaScura)),
      ]),
    );
  }
}
