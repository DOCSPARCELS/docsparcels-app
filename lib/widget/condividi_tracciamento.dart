import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../stile.dart';
import '../testi.dart';
import 'pulsanti.dart';

/// Nota 527: «Condividi» il tracciamento di una spedizione, per email o WhatsApp.
/// Lo stesso pulsante per tutti: tracciamento pubblico (ospite, QR) e dettaglio della spedizione
/// (cliente e staff). Il messaggio ha solo quello che si vede gia' nel tracciamento pubblico:
/// numero, stato, corriere e il link alla pagina del tracciamento del sito Doc's & Parcels
/// (www.docsparcels.com/ricerca?numero=..., nota 544).
/// Niente indirizzi, telefoni o importi. Non si manda niente da solo: si apre la posta o WhatsApp
/// con il testo gia' scritto e chi condivide sceglie a chi mandarlo.
class PulsanteCondividiTracciamento extends StatelessWidget {
  const PulsanteCondividiTracciamento({super.key, required this.numero, this.stato, this.vettore});

  /// AWB (o MOS) con cui si apre la pagina pubblica
  final String numero;
  final String? stato;
  final String? vettore;

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return PulsanteInRilievo(
      altezza: 44,
      onPressed: () => condividiTracciamento(context, numero: numero, stato: stato, vettore: vettore),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.share_outlined, size: 20),
        const SizedBox(width: 8),
        Text(t.t('condividi')),
      ]),
    );
  }
}

/// Nota 544: il link porta al sito Doc's & Parcels (www.docsparcels.com, con la sua grafica), non a My Docs.
/// La pagina «Traccia la spedizione» del sito legge ?numero= e mostra subito l'esito: /ricerca in italiano,
/// /tracking (la copia inglese) per le altre lingue, perche' il sito ha solo italiano e inglese.
const sitoTracciamento = 'https://www.docsparcels.com';

String linkTracciamento(String numero, String lingua) {
  final pagina = lingua == 'it' ? '/ricerca' : '/tracking';
  return Uri.parse('$sitoTracciamento$pagina').replace(queryParameters: {'numero': numero}).toString();
}

/// Fornitori e ripieghi che non sono un corriere: copia di NON_VETTORI in
/// api_flask/utils/vettore_cliente.py del sito (il nome di un fornitore non va mai a un cliente)
const _nonVettori = {
  'SPEDIAMOPRO', 'SPEDIREPRO', 'MONDOSPEDIZIONI', 'MONDO SPEDIZIONI', 'MONDO',
  'GLOBAL SERVICE', 'GLOBALSERVICE', 'UNKNOWN',
};

/// Il corriere da mettere nel messaggio, '' se e' un fornitore (come vettore_per_cliente del sito)
String vettorePubblico(String? vettore) {
  final v = (vettore ?? '').trim();
  return _nonVettori.contains(v.toUpperCase()) ? '' : v;
}

/// Testo del messaggio: numero, stato, corriere e link. Niente dati personali.
String testoTracciamento(Testi t, {required String numero, String? stato, String? vettore}) {
  final righe = <String>[
    '${t.t('numero_tracciamento')}: $numero',
    if ((stato ?? '').trim().isNotEmpty) '${t.t('stato')}: ${stato!.trim()}',
    if (vettorePubblico(vettore).isNotEmpty) '${t.t('vettore')}: ${vettorePubblico(vettore)}',
    '',
    '${t.t('segui_spedizione')}: ${linkTracciamento(numero, t.lingua)}',
  ];
  return righe.join('\n');
}

/// Menu con le due voci (come «Invia etichetta» del dettaglio), poi posta o WhatsApp
Future<void> condividiTracciamento(BuildContext context,
    {required String numero, String? stato, String? vettore}) async {
  final t = Testi.di(context);
  final scelta = await showModalBottomSheet<String>(
    context: context,
    shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          child: Text(t.t('condividi_tracciamento_testo'),
              textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio, fontSize: 13)),
        ),
        ListTile(
          leading: const Icon(Icons.chat_outlined, color: Stile.verde),
          title: Text(t.t('whatsapp')),
          onTap: () => Navigator.pop(c, 'whatsapp'),
        ),
        ListTile(
          leading: const Icon(Icons.email_outlined, color: Stile.verde),
          title: Text(t.t('invia_per_email')),
          onTap: () => Navigator.pop(c, 'email'),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (scelta == null || !context.mounted) return;
  final testo = testoTracciamento(t, numero: numero, stato: stato, vettore: vettore);
  if (scelta == 'email') {
    // mailto senza destinatario: oggetto e testo gia' scritti, l'indirizzo lo sceglie chi condivide
    final posta = Uri(scheme: 'mailto', query: _query({
      'subject': '${t.t('oggetto_tracciamento')} $numero',
      'body': testo,
    }));
    var aperta = false;
    try {
      aperta = await launchUrl(posta, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!aperta && context.mounted) await _condividiDalTelefono(context, testo);
    return;
  }
  // WhatsApp senza destinatario: si sceglie il contatto in WhatsApp. Sul telefono l'app,
  // sul web la pagina wa.me. Se WhatsApp non c'e', la condivisione del telefono.
  final whatsapp = kIsWeb
      ? Uri.parse('https://wa.me/?text=${Uri.encodeComponent(testo)}')
      : Uri.parse('whatsapp://send?text=${Uri.encodeComponent(testo)}');
  var aperto = false;
  try {
    aperto = await launchUrl(whatsapp, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!aperto && context.mounted) await _condividiDalTelefono(context, testo);
}

/// mailto vuole gli spazi come %20 (non +): query scritta a mano
String _query(Map<String, String> parametri) =>
    parametri.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');

Future<void> _condividiDalTelefono(BuildContext context, String testo) async {
  final scatola = context.findRenderObject() as RenderBox?;
  final zona = scatola == null ? null : scatola.localToGlobal(Offset.zero) & scatola.size;
  await Share.share(testo, sharePositionOrigin: zona);
}
