import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../schermate/preventivo.dart';
import '../schermate/traccia_pubblica.dart';
import '../stile.dart';
import '../testi.dart';

/// Nota 434 V20: menu in basso per chi non ha l'account (proposta V19): Preventivo, Traccia,
/// Accedi, nello stesso stile del menu di chi ha l'account. «Accedi» e' l'ingresso (la prima
/// schermata); le altre due si aprono al suo posto.
class MenuOspite extends StatelessWidget {
  const MenuOspite({super.key, required this.attiva});

  /// 0 Preventivo, 1 Traccia, 2 Accedi (ingresso)
  final int attiva;

  void _vai(BuildContext context, int i) {
    if (i == attiva) return;
    final navigatore = Navigator.of(context);
    if (i == 2) {
      navigatore.popUntil((r) => r.isFirst);
      return;
    }
    final schermata = i == 0 ? const SchermataPreventivo(pubblico: true) : const SchermataTracciaPubblica();
    final via = MaterialPageRoute(builder: (_) => schermata);
    if (attiva == 2) {
      navigatore.push(via);
    } else {
      navigatore.pushReplacement(via);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return BordoMenu(
      child: NavigationBar(
        selectedIndex: attiva,
        onDestinationSelected: (i) => _vai(context, i),
        destinations: [
          NavigationDestination(icon: const Icon(Symbols.calculate), label: t.t('menu_preventivo')),
          NavigationDestination(icon: const Icon(Symbols.search), label: t.t('traccia')),
          NavigationDestination(icon: const Icon(Symbols.login), label: t.t('accedi')),
        ],
      ),
    );
  }
}

/// Riga sottile sopra i menu in basso (con e senza account)
class BordoMenu extends StatelessWidget {
  const BordoMenu({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colori.bordo))),
        child: child,
      );
}
