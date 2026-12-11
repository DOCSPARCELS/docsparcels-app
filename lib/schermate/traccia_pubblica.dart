import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/lettore_codice.dart';
import '../widget/barra.dart';
import '../widget/condividi_tracciamento.dart';
import '../widget/menu_ospite.dart';

/// Nota 434 V7: traccia una spedizione senza accesso, dalla schermata di entrata.
/// Con l'AWB o il MOS si vedono stato e passaggi; il server non manda indirizzi, prezzi
/// ne' documenti (solo CAP, citta' e nazione) e limita le ricerche.
class SchermataTracciaPubblica extends StatefulWidget {
  const SchermataTracciaPubblica({super.key, this.numero = ''});

  /// Nota 434 V20: numero scritto nella casella dell'ingresso, cercato subito
  final String numero;

  @override
  State<SchermataTracciaPubblica> createState() => _SchermataTracciaPubblicaState();
}

class _SchermataTracciaPubblicaState extends State<SchermataTracciaPubblica> {
  final _numero = TextEditingController();
  Map<String, dynamic>? _esito;
  String? _errore;
  bool _attesa = false;

  @override
  void initState() {
    super.initState();
    if (widget.numero.isNotEmpty) {
      _numero.text = widget.numero;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _cerca();
      });
    }
  }

  @override
  void dispose() {
    _numero.dispose();
    super.dispose();
  }

  Future<void> _cerca() async {
    final t = Testi.di(context);
    final numero = _numero.text.replaceAll(' ', '').trim();
    FocusScope.of(context).unfocus();
    if (numero.length < 5) {
      setState(() => _errore = t.t('traccia_numero_non_valido'));
      return;
    }
    setState(() {
      _attesa = true;
      _errore = null;
      _esito = null;
    });
    try {
      final r = await Api.tracciaPubblica(numero, t.lingua);
      if (mounted) setState(() => _esito = r);
    } on ErroreApi catch (e) {
      if (!mounted) return;
      setState(() => _errore = switch (e.stato) {
            404 => t.t('traccia_non_trovata'),
            429 => t.t('traccia_troppe_ricerche'),
            400 => t.t('traccia_numero_non_valido'),
            _ => t.errore(e.codice),
          });
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      appBar: barraApp(context, titolo: t.t('traccia_spedizione')),
      // Nota 434 V20: menu di chi non ha l'account
      bottomNavigationBar: const MenuOspite(attiva: 1),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            TextField(
              controller: _numero,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _attesa ? null : _cerca(),
              decoration: InputDecoration(
                labelText: t.t('traccia_numero'),
                prefixIcon: const Icon(Icons.search),
                // Nota 434 V28: fotocamera, legge il QR col MOS o il codice a barre del corriere
                suffixIcon: IconButton(
                  tooltip: t.t('inquadra_codice'),
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: () async {
                    final numero = await LettoreCodice.apri(context);
                    if (numero == null || !mounted) return;
                    _numero.text = numero;
                    _cerca();
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _attesa ? null : _cerca,
              child: _attesa
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(t.t('traccia')),
            ),
            if (_errore != null) ...[
              const SizedBox(height: 16),
              Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
            ],
            if (_esito != null) ..._risultato(t, _esito!),
          ]),
        ),
      ),
    );
  }

  List<Widget> _risultato(Testi t, Map<String, dynamic> r) {
    final eventi = ((r['eventi'] as List?) ?? []).cast<Map<String, dynamic>>();
    Widget riga(String etichetta, dynamic valore) {
      final testo = '${valore ?? ''}'.trim();
      if (testo.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(etichetta, style: TextStyle(color: Stile.grigio, fontSize: 13))),
          Expanded(child: Text(testo, style: TextStyle(fontSize: 13, color: context.colori.testo))),
        ]),
      );
    }

    return [
      const SizedBox(height: 24),
      Text('${r['stato'] ?? ''}',
          style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 17)),
      const SizedBox(height: 10),
      riga('AWB', r['numero']),
      riga(t.t('vettore'), r['vettore']),
      riga(t.t('partenza'), r['partenza']),
      riga(t.t('arrivo'), r['arrivo']),
      if (r['consegna'] != null)
        riga(t.t(r['consegnata'] == true ? 'consegnata_il' : 'consegna_prevista'), r['consegna']),
      if (r['errore_corriere'] == true)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(t.t('traccia_corriere_non_risponde'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
        ),
      // Nota 527: condividere il tracciamento per email o WhatsApp, per tutti
      if ('${r['numero'] ?? _numero.text}'.trim().isNotEmpty) ...[
        const SizedBox(height: 14),
        PulsanteCondividiTracciamento(
          numero: '${r['numero'] ?? _numero.text}'.replaceAll(' ', '').trim(),
          stato: '${r['stato'] ?? ''}',
          vettore: '${r['vettore'] ?? ''}',
        ),
      ],
      const SizedBox(height: 16),
      Text(t.t('tracciamento'), style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600)),
      if (eventi.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(t.t('nessun_passaggio'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
        ),
      for (final e in eventi)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 80,
              child: Text('${e['data'] ?? ''}\n${e['ora'] ?? ''}', style: TextStyle(color: Stile.grigio, fontSize: 12)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['descrizione'] ?? ''}', style: TextStyle(fontSize: 13, color: context.colori.testo)),
                if ('${e['luogo'] ?? ''}'.trim().isNotEmpty)
                  Text('${e['luogo']}', style: TextStyle(color: Stile.grigio, fontSize: 12)),
              ]),
            ),
          ]),
        ),
    ];
  }
}
