import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../testi.dart';

/// Nota 434 V21: sezione «Notifiche» del profilo. Il gestionale oggi non ha preferenze per tipo
/// di notifica: c'e' solo il si'/no delle notifiche sul telefono (app_dispositivi.notifiche_attive),
/// ed e' quello che si accende e si spegne qui.
class PreferenzeNotifiche extends StatefulWidget {
  const PreferenzeNotifiche({super.key});

  @override
  State<PreferenzeNotifiche> createState() => _PreferenzeNotificheState();
}

class _PreferenzeNotificheState extends State<PreferenzeNotifiche> {
  bool? _attive;
  bool _attesa = false;

  @override
  void initState() {
    super.initState();
    Notifiche.attiveSulTelefono().then((v) {
      if (mounted) setState(() => _attive = v);
    });
  }

  Future<void> _cambia(bool attive) async {
    final t = Testi.di(context);
    setState(() => _attesa = true);
    final ok = await Notifiche.impostaAttive(attive, t.lingua);
    if (!mounted) return;
    setState(() {
      _attesa = false;
      if (ok) _attive = attive;
    });
    if (!ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.errore('generico'), textAlign: TextAlign.center)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    // Nota 434 V50 V35: «Ricevi le notifiche» in grassetto, sotto la spiegazione in grigio, a destra l'interruttore verde
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.t('notifiche_telefono'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(t.t('notifiche_telefono_testo'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
        ]),
      ),
      const SizedBox(width: 12),
      Switch(
        activeThumbColor: Colors.white,
        activeTrackColor: context.temaScuro ? Stile.verde : Stile.verdePulsanti,
        // nota 434 V50 V36 V2: niente bordo grigio attorno all'interruttore spento
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        value: _attive ?? false,
        onChanged: _attive == null || _attesa ? null : _cambia,
      ),
    ]);
  }
}

/// Nota 545: «email alla generazione». E' contatti.email_generazione del cliente, lo stesso
/// interruttore del profilo del sito e della scheda contatto dell'admin. Senza codice cliente
/// (staff) il server risponde disponibile: false e la riga non compare.
class PreferenzaEmailGenerazione extends StatefulWidget {
  const PreferenzaEmailGenerazione({super.key});

  @override
  State<PreferenzaEmailGenerazione> createState() => _PreferenzaEmailGenerazioneState();
}

class _PreferenzaEmailGenerazioneState extends State<PreferenzaEmailGenerazione> {
  bool? _acceso;
  bool _disponibile = false;
  bool _attesa = false;

  @override
  void initState() {
    super.initState();
    Api.preferenzeEmail().then((d) {
      if (!mounted) return;
      setState(() {
        _disponibile = d['disponibile'] == true;
        _acceso = d['email_generazione'] == true;
      });
    }).catchError((_) {});
  }

  Future<void> _cambia(bool acceso) async {
    final t = Testi.di(context);
    setState(() => _attesa = true);
    var ok = false;
    try {
      final d = await Api.salvaPreferenzeEmail(acceso);
      ok = d['email_generazione'] == acceso;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _attesa = false;
      if (ok) _acceso = acceso;
    });
    if (!ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.errore('generico'), textAlign: TextAlign.center)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_disponibile) return const SizedBox.shrink();
    final t = Testi.di(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.t('email_generazione'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(t.t('email_generazione_testo'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ]),
        ),
        const SizedBox(width: 12),
        Switch(
          activeThumbColor: Colors.white,
          activeTrackColor: context.temaScuro ? Stile.verde : Stile.verdePulsanti,
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          value: _acceso ?? false,
          onChanged: _acceso == null || _attesa ? null : _cambia,
        ),
      ]),
    );
  }
}
