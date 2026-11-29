import 'package:flutter/material.dart';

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
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: Stile.verde,
        title: Text(t.t('notifiche_telefono')),
        subtitle: Text(t.t('notifiche_telefono_testo'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
        value: _attive ?? false,
        onChanged: _attive == null || _attesa ? null : _cambia,
      ),
    ]);
  }
}
