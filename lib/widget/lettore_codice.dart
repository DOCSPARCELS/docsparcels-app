import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../stile.dart';
import '../testi.dart';
import 'barra.dart';

/// Nota 434 V28: legge con la fotocamera il QR col MOS (fogli, email e ricevute di Doc's & Parcels)
/// o il codice a barre del corriere (AWB). Ritorna il numero da tracciare, null se si chiude.
class LettoreCodice extends StatefulWidget {
  const LettoreCodice({super.key});

  static Future<String?> apri(BuildContext context) =>
      Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const LettoreCodice()));

  /// Numero dal contenuto letto: dal QR (…/traccia?numero=<MOS>) il numero, altrimenti il codice
  static String? numeroDa(String? letto) {
    final testo = (letto ?? '').trim();
    if (testo.isEmpty) return null;
    final indirizzo = Uri.tryParse(testo);
    final numero = indirizzo?.queryParameters['numero'];
    if (indirizzo != null && indirizzo.hasScheme && numero != null && numero.trim().isNotEmpty) {
      return numero.trim();
    }
    if (indirizzo != null && indirizzo.hasScheme) return null; // un altro indirizzo: non e' una spedizione
    return testo.replaceAll(' ', '');
  }

  @override
  State<LettoreCodice> createState() => _LettoreCodiceState();
}

class _LettoreCodiceState extends State<LettoreCodice> {
  final _controllo = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _letto = false;

  @override
  void dispose() {
    _controllo.dispose();
    super.dispose();
  }

  void _trovato(BarcodeCapture cattura) {
    if (_letto) return;
    for (final codice in cattura.barcodes) {
      final numero = LettoreCodice.numeroDa(codice.rawValue);
      if (numero != null && numero.length >= 5) {
        _letto = true;
        Navigator.of(context).pop(numero);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      appBar: barraApp(context, titolo: t.t('inquadra_codice')),
      body: Stack(children: [
        MobileScanner(
          controller: _controllo,
          onDetect: _trovato,
          errorBuilder: (context, errore) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(t.t('fotocamera_negata'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 260,
            height: 180,
            decoration: BoxDecoration(border: Border.all(color: Stile.verde, width: 3), borderRadius: Stile.angoli),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 32,
          child: Text(t.t('inquadra_codice_testo'),
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14)),
        ),
      ]),
    );
  }
}
