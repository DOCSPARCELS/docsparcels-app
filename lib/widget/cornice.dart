import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../stile.dart';
import '../testi.dart';

/// Nota 434 V20: cornice di tutte le schermate, con e senza account.
/// In cima la barra blu con telefono ed email (scritte centrate in altezza, si toccano),
/// in fondo la riga «Doc's & Parcels ®», sotto il menu quando c'e'. Si mette una volta sola
/// attorno all'app (main.dart): le schermate non la ripetono.
/// Con la tastiera aperta la riga in fondo si nasconde, cosi' i campi restano visibili.
/// Nota 638: la tastiera si chiude in tutti i campi toccando fuori dal campo e, su iPhone, con «Fine»
/// nella barra sopra la tastiera (quelle coi numeri non hanno un tasto per chiudersi).
class CorniceApp extends StatelessWidget {
  const CorniceApp({super.key, required this.child});

  final Widget child;

  /// Nota 434 V50 V33: la home ha telefono ed email nella sua testata; mentre e' in vista la barra
  /// in cima resta blu ma senza le due scritte (lo imposta la home con [osservatore])
  static final contattiNascosti = ValueNotifier<bool>(false);

  /// Avvisa la home quando torna in vista o viene coperta da un'altra schermata (main.dart)
  static final osservatore = RouteObserver<PageRoute<dynamic>>();

  static const email = 'info@docsparcels.com';
  static const telefono = '+39 06 7720 3074';
  static const _scritta = TextStyle(
      fontFamily: 'Montserrat', color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500, height: 1.2);

  /// Altezza della barra con «Fine» sopra la tastiera (nota 638)
  static const altezzaFine = 44.0;

  /// Il cursore e' in un campo dell'app (non in una pagina web, che ha gia' la sua barra)
  static bool get _inUnCampo =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null;

  static void _chiudiTastiera() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: FocusManager.instance, builder: (context, _) => _cornice(context));

  Widget _cornice(BuildContext context) {
    final mq = MediaQuery.of(context);
    final tastiera = mq.viewInsets.bottom > 0;
    final fine = tastiera && defaultTargetPlatform == TargetPlatform.iOS && _inUnCampo;
    final sotto = tastiera ? 0.0 : mq.padding.bottom;
    // le schermate dentro la cornice non hanno piu' i margini di sistema in alto (e in basso, se c'e' la riga)
    final dentro = mq.copyWith(
      padding: mq.padding.copyWith(top: 0, bottom: tastiera ? mq.padding.bottom : 0),
      viewPadding: mq.viewPadding.copyWith(top: 0, bottom: tastiera ? mq.viewPadding.bottom : 0),
      // le schermate si fermano sopra la barra con «Fine», non sopra la tastiera
      viewInsets: fine ? mq.viewInsets.copyWith(bottom: mq.viewInsets.bottom + altezzaFine) : mq.viewInsets,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Stile.blu,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Stile.blu,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      // Material: sopra il navigatore non ce n'e' uno, e servono InkWell e lo stile del testo
      child: Material(
        color: Stile.blu,
        child: Column(children: [
          ValueListenableBuilder<bool>(
            valueListenable: contattiNascosti,
            builder: (_, nascosti, barra) => nascosti ? SizedBox(height: mq.padding.top) : barra!,
            child: Padding(
            padding: EdgeInsets.only(top: mq.padding.top, left: mq.padding.left, right: mq.padding.right),
            child: SizedBox(
              height: 34,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                // sui telefoni piccoli le due scritte si rimpiccioliscono invece di uscire dalla barra
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _Contatto(
                          icona: Icons.phone,
                          testo: telefono,
                          indirizzo: Uri(scheme: 'tel', path: telefono.replaceAll(' ', ''))),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: _Contatto(testo: email, indirizzo: Uri(scheme: 'mailto', path: email)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          ),
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              // un tocco su un pulsante, un campo o un elenco resta loro: qui arrivano solo quelli a vuoto
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                excludeFromSemantics: true,
                onTap: tastiera ? _chiudiTastiera : null,
                child: MediaQuery(data: dentro, child: ClipRect(child: child)),
              ),
              if (fine)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: mq.viewInsets.bottom,
                  height: altezzaFine,
                  child: const _BarraFine(),
                ),
            ]),
          ),
          if (!tastiera)
            Padding(
              padding: EdgeInsets.only(bottom: sotto),
              child: const SizedBox(
                height: 30,
                width: double.infinity,
                // ® un po' staccato da «Parcels» (nota 373 V9)
                child: Center(child: Text("Doc's & Parcels ®", style: _scritta)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Nota 638: «Fine» sopra la tastiera dell'iPhone
class _BarraFine extends StatelessWidget {
  const _BarraFine();

  @override
  Widget build(BuildContext context) => Material(
        color: context.colori.card,
        shape: Border(top: BorderSide(color: context.colori.bordo)),
        child: Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Stile.verdeTesto,
              minimumSize: const Size(80, CorniceApp.altezzaFine),
              textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w700),
            ),
            onPressed: CorniceApp._chiudiTastiera,
            child: Text(Testi.di(context).t('tastiera_fine')),
          ),
        ),
      );
}

class _Contatto extends StatelessWidget {
  const _Contatto({required this.testo, required this.indirizzo, this.icona});

  final String testo;
  final Uri indirizzo;
  final IconData? icona;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          try {
            await launchUrl(indirizzo);
          } catch (_) {}
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icona != null) ...[Icon(icona, size: 13, color: Colors.white), const SizedBox(width: 5)],
            Text(testo, style: CorniceApp._scritta),
          ]),
        ),
      );
}
