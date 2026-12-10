import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/pulsanti.dart';
import 'testi_admin.dart';

/// Nota 510 V10: nel dettaglio dello staff, spedizione non ancora generata: «Richiedi pagamento»
/// manda al cliente la richiesta di pagamento (carta o bonifico) con la stessa funzione del
/// gestionale (popup di Genera). Compare solo quando il gestionale dice che va chiesto
/// (cliente prepagato o in rimessa diretta, senza modalita' gia' decisa).
class RichiestaPagamentoStaff extends StatefulWidget {
  const RichiestaPagamentoStaff({super.key, required this.spedizioneId});

  final int spedizioneId;

  @override
  State<RichiestaPagamentoStaff> createState() => _RichiestaPagamentoStaffState();
}

class _RichiestaPagamentoStaffState extends State<RichiestaPagamentoStaff> {
  Map<String, dynamic>? _opzioni;
  bool _attesa = false;

  @override
  void initState() {
    super.initState();
    Api.opzioniPagamentoStaff(widget.spedizioneId).then((o) {
      if (mounted) setState(() => _opzioni = o);
    }).catchError((_) {});
  }

  Future<void> _chiedi() async {
    final t = Testi.di(context);
    final metodo = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
            child: Text(TestiAdmin.t('richiedi_pagamento_a').replaceAll('{c}', '${_opzioni?['societa'] ?? ''}'),
                textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ),
          for (final (m, icona) in [('carta', Icons.credit_card), ('bonifico', Icons.account_balance)])
            ListTile(
              leading: Icon(icona, color: Stile.verde),
              title: Text(t.t('metodo_$m')),
              onTap: () => Navigator.pop(c, m),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (metodo == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(TestiAdmin.t('richiedi_pagamento_domanda'), textAlign: TextAlign.center),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla'))),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('invia'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _attesa = true);
    try {
      await Api.richiediPagamentoStaff(widget.spedizioneId, metodo);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(TestiAdmin.t('richiesta_pagamento_inviata'), textAlign: TextAlign.center)));
      setState(() => _opzioni = {..._opzioni!, 'chiedere': false, 'inviata': true});
    } on ErroreApi catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.messaggio ?? t.errore(e.codice), textAlign: TextAlign.center)));
      }
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _opzioni;
    if (o == null) return const SizedBox.shrink();
    final attesa = (o['attesa'] as Map?)?.cast<String, dynamic>();
    if (attesa != null || o['inviata'] == true) {
      // gia' chiesta: si dice quando, come nel gestionale
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
            attesa?['inviata'] != null
                ? TestiAdmin.t('pagamento_gia_chiesto').replaceAll('{q}', '${attesa!['inviata']}')
                : TestiAdmin.t('richiesta_pagamento_inviata'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Stile.grigio, fontSize: 13)),
      );
    }
    if (o['chiedere'] != true) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PulsanteInRilievo(
        altezza: 44,
        onPressed: _attesa ? null : _chiedi,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _attesa
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.request_quote_outlined, size: 20),
          const SizedBox(width: 10),
          Text(TestiAdmin.t('richiedi_pagamento')),
        ]),
      ),
    );
  }
}
