import 'package:flutter/material.dart';

/// Nota 739 V2: un tocco, un'azione. Il pulsante che usa [unTocco] si spegne subito, prima di
/// controlli e chiamate al server: un secondo tocco mentre la prima esecuzione lavora non parte
/// (prima un doppio tocco su «Avanti» faceva due passi e saltava la pagina dei colli). Alla fine
/// [occupato] torna falso sempre, anche con un errore, un avviso chiuso o la rete che cade.
mixin UnTocco<T extends StatefulWidget> on State<T> {
  bool occupato = false;

  Future<void> unTocco(Future<void> Function() azione) async {
    if (occupato) return;
    setState(() => occupato = true);
    try {
      await azione();
    } finally {
      occupato = false;
      if (mounted) setState(() {});
    }
  }
}
