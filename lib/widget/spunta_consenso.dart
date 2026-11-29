import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../stile.dart';
import '../testi.dart';

/// Nota 434 V28: pagine del sito con privacy e condizioni generali di trasporto
const indirizzoPrivacy = 'https://www.docsparcels.com/privacy-policy';
const indirizzoCondizioni = 'https://www.docsparcels.com/termini-condizioni-generali-di-trasporto';

Future<void> apriPaginaSito(String indirizzo) async {
  try {
    if (await launchUrl(Uri.parse(indirizzo), mode: LaunchMode.inAppBrowserView)) return;
  } catch (_) {}
  try {
    await launchUrl(Uri.parse(indirizzo));
  } catch (_) {}
}

/// Spunta con il testo del consenso e, se c'e', il link «Leggi» alla pagina del sito.
class SpuntaConsenso extends StatelessWidget {
  const SpuntaConsenso({
    super.key,
    required this.valore,
    required this.testo,
    required this.onChanged,
    this.indirizzo,
    this.errore = false,
  });

  final bool valore;
  final String testo;
  final ValueChanged<bool> onChanged;
  final String? indirizzo;
  final bool errore;

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Checkbox(
        value: valore,
        activeColor: Stile.verde,
        side: BorderSide(color: errore ? Stile.rosso : Stile.grigio, width: errore ? 2 : 1),
        onChanged: (v) => onChanged(v == true),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: GestureDetector(
            onTap: () => onChanged(!valore),
            child: Text(testo, style: TextStyle(color: errore ? Stile.rosso : context.colori.testo, fontSize: 13)),
          ),
        ),
      ),
      if (indirizzo != null)
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Stile.verdeTesto),
          onPressed: () => apriPaginaSito(indirizzo!),
          child: Text(t.t('leggi')),
        ),
    ]);
  }
}
