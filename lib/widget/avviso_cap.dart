import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../stile.dart';
import '../testi.dart';

/// Nota 725 V3: avviso (non un errore) quando il CAP non esiste per quella citta' (Milano con
/// 20120). [AvvisoCap] da' il bordo arancione alla casella del CAP, [AvvisoCapScritta] mette la
/// scritta sotto la riga del CAP (larga quanto la riga, anche a 320 punti). Non blocca niente e
/// sparisce col CAP giusto. Se il campo e' gia' segnato in rosso (errore) vale il rosso.
class AvvisoCap extends StatelessWidget {
  const AvvisoCap({super.key, required this.avviso, required this.child});

  final ValueListenable<bool> avviso;
  final Widget child;

  static const _bordo =
      OutlineInputBorder(borderRadius: Stile.angoli, borderSide: BorderSide(color: Stile.avviso, width: 1.5));

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: avviso,
        child: child,
        builder: (context, attivo, figlio) {
          if (!attivo) return figlio!;
          final tema = Theme.of(context);
          return Theme(
            data: tema.copyWith(
              inputDecorationTheme: tema.inputDecorationTheme.copyWith(enabledBorder: _bordo, focusedBorder: _bordo),
            ),
            child: figlio!,
          );
        },
      );
}

class AvvisoCapScritta extends StatelessWidget {
  const AvvisoCapScritta({super.key, required this.avviso});

  final ValueListenable<bool> avviso;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: avviso,
        builder: (context, attivo, _) => !attivo
            ? const SizedBox.shrink()
            // i campi hanno gia' 12 di margine sotto: la scritta sale vicino alla casella
            : Transform.translate(
                offset: const Offset(0, -8),
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 4),
                  child: Text(Testi.di(context).t('cap_non_trovato'),
                      style: const TextStyle(color: Stile.avviso, fontSize: 12, fontWeight: FontWeight.w500)),
                ),
              ),
      );
}
