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

/// Nota 567 V3: tabellina delle notifiche del cliente, le stesse caselle del profilo del sito
/// e della scheda contatto dell'admin. Righe = tipi (generazione, partita, consegnata, alert,
/// assistenza), colonne = «Per email» e «Nel programma/app»; la casella e' la colonna
/// notif_<tipo>_<canale> di contatti. Prende il posto di «email alla generazione» (nota 545).
/// Senza codice cliente (staff) o con un server che non la conosce ancora non compare.
class TabellaNotifiche extends StatefulWidget {
  const TabellaNotifiche({super.key});

  static const tipi = ['generazione', 'partita', 'consegnata', 'alert', 'assistenza'];
  static const canali = ['email', 'app'];

  /// Nota 567 V5: colore del nome della riga, come sul sito (la descrizione resta grigia).
  static const colori = {
    'generazione': Color(0xFF8BC34A),
    'partita': Color(0xFF8BC34A),
    'consegnata': Color(0xFF8BC34A),
    'alert': Color(0xFFFF6600),
    'assistenza': Color(0xFFFF0000),
  };

  @override
  State<TabellaNotifiche> createState() => _TabellaNotificheState();
}

class _TabellaNotificheState extends State<TabellaNotifiche> {
  Map<String, bool> _caselle = {};
  bool _disponibile = false;
  final Set<String> _inAttesa = {};

  @override
  void initState() {
    super.initState();
    Api.preferenzeEmail().then((d) {
      if (!mounted) return;
      setState(() {
        _disponibile = d['disponibile'] == true && d.containsKey('notif_generazione_email');
        _caselle = {
          for (final tipo in TabellaNotifiche.tipi)
            for (final canale in TabellaNotifiche.canali)
              'notif_${tipo}_$canale': d['notif_${tipo}_$canale'] == true,
        };
      });
    }).catchError((_) {});
  }

  Future<void> _cambia(String chiave, bool acceso) async {
    final t = Testi.di(context);
    setState(() {
      _inAttesa.add(chiave);
      _caselle[chiave] = acceso;
    });
    var ok = false;
    try {
      final d = await Api.salvaPreferenzaCliente(chiave, acceso);
      ok = d[chiave] == acceso;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _inAttesa.remove(chiave);
      if (!ok) _caselle[chiave] = !acceso;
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
    final linea = BorderSide(color: Stile.grigio.withValues(alpha: 0.25));
    // Nota 567 V5: «email» stretta, «Programma/App» un po' piu' larga perche' stia su una riga;
    // intestazioni grandi quanto il testo d'aiuto sopra (13)
    const larghezze = {'email': 64.0, 'app': 112.0};
    Widget titolo(String canale, String testo) => SizedBox(
          width: larghezze[canale],
          child: Text(testo,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(color: Stile.grigio, fontSize: 13, fontWeight: FontWeight.w600)),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.t('notif_tabella_sotto'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(border: Border(bottom: linea)),
          child: Row(children: [
            const Expanded(child: SizedBox()),
            titolo('email', t.t('notif_per_email')),
            titolo('app', t.t('notif_nel_programma')),
          ]),
        ),
        for (final tipo in TabellaNotifiche.tipi)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(border: tipo == TabellaNotifiche.tipi.last ? null : Border(bottom: linea)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.t('notif_riga_$tipo'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: TabellaNotifiche.colori[tipo])),
                  const SizedBox(height: 2),
                  Text(t.t('notif_riga_${tipo}_testo'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
                ]),
              ),
              for (final canale in TabellaNotifiche.canali)
                SizedBox(
                  width: larghezze[canale],
                  child: Center(
                    child: SwitchQuadrato(
                      acceso: _caselle['notif_${tipo}_$canale'] ?? false,
                      onChanged: _inAttesa.contains('notif_${tipo}_$canale')
                          ? null
                          : (v) => _cambia('notif_${tipo}_$canale', v),
                    ),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}

/// Nota 567 V3: interruttore quadrato piccolo, come quelli delle card del Pannello server
/// (angoli 2px, acceso #1A6B3C, spento #4a5568), 28x14 con il quadratino da 10.
class SwitchQuadrato extends StatelessWidget {
  final bool acceso;
  final ValueChanged<bool>? onChanged;
  const SwitchQuadrato({super.key, required this.acceso, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: acceso,
      enabled: onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!acceso),
        // area di tocco piu' grande dello switch, che resta piccolo
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Opacity(
            opacity: onChanged == null ? 0.6 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 28,
              height: 14,
              padding: const EdgeInsets.all(2),
              alignment: acceso ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: acceso ? const Color(0xFF1A6B3C) : const Color(0xFF4A5568),
                borderRadius: BorderRadius.circular(2),
              ),
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
