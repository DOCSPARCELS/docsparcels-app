import 'package:flutter/material.dart';

import '../stile.dart';
import 'pulsanti.dart';

/// Nota 434 V50 V35: card di un servizio, la stessa per le tariffe del preventivo e per i servizi
/// della nuova spedizione. Nota 464 V7: a sinistra la riga piena (7 px) del colore del servizio e la
/// sfumatura dello stesso colore fino a circa l'80% della card; sotto il nome la scritta con il tempo
/// di consegna; a destra il prezzo verde e sotto «IVA incl.». Toccata: bordo di 2 px
/// del colore del servizio e in basso a destra «Spedisci» col fondo del colore, in rilievo.
class ServizioCard extends StatelessWidget {
  const ServizioCard({
    super.key,
    required this.nome,
    required this.colore,
    required this.prezzo,
    required this.scelto,
    required this.onTap,
    required this.testoSpedisci,
    this.testoIva,
    this.onSpedisci,
    this.onInfo,
    this.sottotitolo,
    this.tempo,
    this.areaRemota,
    this.picco,
    this.sotto,
    this.spento = false,
    this.aperto,
    this.conSpedisci = true,
  });

  /// Nota 530 (staff): contenuto dentro la card, sotto nome e prezzo (le card dei fornitori): la
  /// riga del colore resta alta quanto tutto il box
  final Widget? sotto;

  /// Nota 530: card «spenta» (meno luminosa) quando un altro servizio e' quello scelto, come i box
  /// .dimmed del gestionale
  final bool spento;

  /// Nota 530: non null = la card si apre e si chiude (freccia sotto il prezzo)
  final bool? aperto;

  /// Nota 530: false = niente «Spedisci» anche se la card e' scelta (box dei fornitori dello staff)
  final bool conSpedisci;

  /// Nota 461 V3 / 464 V7: scritta sotto il nome («Consegna a domicilio», «Consegna in un centro
  /// autorizzato»...)
  final String? sottotitolo;

  /// Nota 464 V7: tempo di consegna («1/2 gg»), in grassetto dopo la scritta
  final String? tempo;

  /// Nota 457 V3: «Area remota» in arancione sotto l'importo, quando il prezzo comprende il
  /// supplemento; null = non si mostra
  final String? areaRemota;

  /// Nota 561: «Picco stagionale +10%: € 3,75» sotto l'importo, quando il prezzo lo comprende
  final String? picco;

  final String nome;
  final Color colore;

  /// Importo gia' scritto («€ 7,60»)
  final String prezzo;

  /// «IVA incl.»; null = non si mostra
  final String? testoIva;
  final bool scelto;
  final VoidCallback onTap;
  final String testoSpedisci;
  final VoidCallback? onSpedisci;

  /// La «i» dei servizi Point (solo nella nuova spedizione)
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final tenue = context.temaScuro ? const Color(0xFFD0D3D8) : const Color(0xFF6B6F78);
    // Nota 464 V7: scritta sotto il nome nera in tema chiaro, chiara in tema scuro
    final coloreScritta = context.temaScuro ? Colors.white : Colors.black;
    final conScritta = sottotitolo != null && sottotitolo!.isNotEmpty;
    final conTempo = tempo != null && tempo!.isNotEmpty;
    final card = Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: context.colori.card,
        shape: RoundedRectangleBorder(
          borderRadius: Stile.angoli,
          // Nota 510 V26: il box scelto non e' bordato: e' piu' luminoso (gli altri spenti)
          side: BorderSide(color: context.colori.bordo, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // Nota 464 V7: sfumatura del colore del servizio fino a circa l'80% della card
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colore.withValues(alpha: 0.38), colore.withValues(alpha: 0)],
                stops: const [0, 0.8],
              ),
            ),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // riga del colore del servizio. Nota 510 V26: un po' sfumata, si fonde con il box
                Container(
                  width: 7,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [colore, Color.lerp(colore, Colors.white, 0.18)!]),
                  ),
                ),
                Expanded(
                  child: Padding(
                    // Nota 510 V27: box un po' piu' bassi (meno spazio sopra e sotto)
                    padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      // tutte le card alte uguali, con o senza scritta: il nome resta centrato
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(children: [
                                    Flexible(
                                      child: Text(nome,
                                          // nota 434 V50 V36: nome e prezzo grandi come la scritta di «Calcola»
                                          style: TextStyle(
                                              fontSize: 16, fontWeight: FontWeight.w600, color: context.colori.testo)),
                                    ),
                                    if (onInfo != null)
                                      InkWell(
                                        onTap: onInfo,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          child: Icon(Icons.info_outline, size: 17, color: Stile.verdeTesto),
                                        ),
                                      ),
                                  ]),
                                  if (conScritta) ...[
                                    const SizedBox(height: 2),
                                    Text.rich(
                                      TextSpan(text: sottotitolo, children: [
                                        // il tempo non va mai a capo da solo: spazi non divisibili
                                        if (conTempo) ...[
                                          const TextSpan(text: ' \u00B7\u00A0'),
                                          TextSpan(
                                              text: tempo!.replaceAll(' ', '\u00A0'),
                                              style: const TextStyle(fontWeight: FontWeight.w700)),
                                        ],
                                      ]),
                                      style: TextStyle(color: coloreScritta, fontSize: 12),
                                    ),
                                  ],
                                ]),
                          ),
                          const SizedBox(width: 8),
                          // Nota 464 V7: «IVA incl.» sotto l'importo, allineato a destra
                          Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(prezzo,
                                    style: TextStyle(
                                        color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 16)),
                                if (areaRemota != null)
                                  Text(areaRemota!,
                                      style: TextStyle(
                                          color: context.temaScuro ? const Color(0xFFFF9800) : const Color(0xFFE65100),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12)),
                                if (picco != null)
                                  Text(picco!,
                                      style: TextStyle(
                                          color: context.temaScuro ? const Color(0xFFFFB74D) : const Color(0xFFE65100),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12)),
                                if (testoIva != null) Text(testoIva!, style: TextStyle(color: tenue, fontSize: 12)),
                              ]),
                        ]),
                      ),
                      if (sotto != null) sotto!,
                      // Nota 510 V26: la freccia verde in basso a destra apre e chiude il box
                      if (aperto != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(aperto! ? Icons.expand_less : Icons.expand_more, color: Stile.verdeTesto, size: 24),
                          ),
                        ),
                      if (scelto && conSpedisci) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: PulsanteInRilievo(
                            onPressed: onSpedisci,
                            colore: colore,
                            altezza: 38,
                            larghezza: 112,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child:
                                Text(testoSpedisci, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ],
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    // Nota 530: spenta ma leggibile, come i box non scelti del gestionale
    return spento ? Opacity(opacity: 0.55, child: card) : card;
  }
}

/// Nota 434 V50 V35: Documenti / Merce, quello scelto verde (pieno, sfumato come i pulsanti),
/// l'altro col bordo sottile. [errore] = bordo rosso se manca la scelta.
class ServizioSceltaDueVoci extends StatelessWidget {
  const ServizioSceltaDueVoci({
    super.key,
    required this.sinistra,
    required this.destra,
    required this.scelta,
    required this.onScelta,
    this.errore = false,
  });

  final String sinistra;
  final String destra;

  /// true = sinistra, false = destra, null = nessuna
  final bool? scelta;
  final ValueChanged<bool> onScelta;
  final bool errore;

  @override
  Widget build(BuildContext context) {
    Widget voce(String testo, bool lato) {
      final attiva = scelta == lato;
      return Expanded(
        child: InkWell(
          // Nota 715: il tocco lo prende la voce, non il «tocco fuori» della schermata: si chiudono qui
          // tastiera ed elenco dei suggerimenti, se no il cursore resta (e torna) sul campo Citta'
          onTap: () {
            FocusScope.of(context).unfocus();
            onScelta(lato);
          },
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: attiva
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(Stile.verdePulsanti, Colors.white, 0.14)!, Stile.verdePulsanti],
                    )
                  : null,
              border: attiva ? null : Border.all(color: context.colori.bordoCampi),
            ),
            child: Text(testo,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: attiva ? Colors.white : context.colori.testo)),
          ),
        ),
      );
    }

    return Container(
      decoration: errore ? BoxDecoration(border: Border.all(color: Stile.rosso, width: 2)) : null,
      child: Row(children: [voce(sinistra, true), voce(destra, false)]),
    );
  }
}

/// Nota 434 V50 V35: «+ Aggiungi collo», solo la scritta verde, allineata a sinistra
class ServizioAggiungiCollo extends StatelessWidget {
  const ServizioAggiungiCollo({super.key, required this.testo, required this.onPressed});

  final String testo;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Stile.verdeTesto,
            padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
            textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w600),
          ),
          onPressed: onPressed,
          child: Text('+ $testo'),
        ),
      );
}

/// Nota 434 V50 V35: «Indietro» e simili, bordo e scritta verdi
class ServizioPulsanteBordo extends StatelessWidget {
  const ServizioPulsanteBordo({super.key, required this.testo, required this.onPressed, this.icona});

  final String testo;
  final VoidCallback? onPressed;
  final IconData? icona;

  @override
  Widget build(BuildContext context) {
    final stile = OutlinedButton.styleFrom(
      foregroundColor: Stile.verdeTesto,
      side: BorderSide(color: Stile.bordoVerde),
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      minimumSize: const Size.fromHeight(46),
      textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w600),
    );
    final scritta = Text(testo, textAlign: TextAlign.center);
    if (icona == null) return OutlinedButton(style: stile, onPressed: onPressed, child: scritta);
    return OutlinedButton.icon(style: stile, onPressed: onPressed, icon: Icon(icona, size: 18), label: scritta);
  }
}

/// Nota 434 V50 V35: scelta a pallino compatta (pallino allineato al bordo sinistro, scritta subito
/// accanto), come nelle immagini decise: azienda/privato e Sì/No del ritiro
class ServizioRadio<T> extends StatelessWidget {
  const ServizioRadio({
    super.key,
    required this.valore,
    required this.gruppo,
    required this.testo,
    required this.onChanged,
  });

  final T valore;
  final T? gruppo;
  final String testo;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    // Nota 715: come Documenti/Merce, scegliendo si chiudono tastiera ed elenco dei suggerimenti
    void scegli(T? v) {
      FocusScope.of(context).unfocus();
      onChanged(v);
    }

    return InkWell(
        onTap: () => scegli(valore),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Radio<T>(
              value: valore,
              groupValue: gruppo,
              onChanged: scegli,
              activeColor: Stile.verde,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(testo, style: TextStyle(fontSize: 16, color: context.colori.testo))),
          ]),
        ),
      );
  }
}

/// Nota 434 V50 V35: decorazione delle quattro caselle di peso e misure su una riga: margini interni
/// piu' stretti, cosi' l'etichetta («Lung. cm») sul bordo non si taglia
InputDecoration servizioDecorazioneMisura(InputDecoration base) =>
    base.copyWith(contentPadding: const EdgeInsets.fromLTRB(8, 14, 4, 12));

/// Nota 464 V7: scritta sotto il nome della card. Quale scritta la decide il server
/// (etichetta_consegna: home_point / point_home / point_point / domicilio); senza il campo
/// (server non ancora aggiornato) valgono i servizi con il punto, come prima.
String? scrittaServizio(Map<String, dynamic> s, String Function(String) t) {
  final chiave = s.containsKey('etichetta_consegna')
      ? s['etichetta_consegna']
      : switch (s['id']) {
          810 => 'point_home',
          14 => 'point_point',
          811 || 812 || 813 || 814 => 'home_point',
          _ => null,
        };
  return switch (chiave) {
    'point_home' => t('etichetta_point_home'),
    'point_point' => t('etichetta_point_point'),
    'home_point' => t('etichetta_home_point'),
    'domicilio' => t('etichetta_domicilio'),
    _ => null,
  };
}

/// Nota 457 V3: scritta «Area remota» quando il prezzo del servizio comprende il supplemento
/// (campo area_remota del server, uguale a quello del sito); altrimenti null.
String? scrittaAreaRemota(Map<String, dynamic> s, String Function(String) t) {
  final v = s['area_remota'];
  final importo = v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
  return importo > 0 ? t('area_remota') : null;
}

/// Nota 561: «Picco stagionale +10%», null se il prezzo non comprende il picco
/// (campi picco_stagionale e picco_percentuale del server, uguali a quelli del sito).
String? etichettaPicco(Map<String, dynamic> s, String Function(String) t) {
  num n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}') ?? 0;
  if (n(s['picco_stagionale']) <= 0) return null;
  final perc = n(s['picco_percentuale']).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '${t('picco_stagionale')} +${perc.replaceAll('.', ',')}%';
}

/// Nota 561: la stessa scritta con l'importo, per il box del servizio
String? scrittaPicco(Map<String, dynamic> s, String Function(String) t, String Function(num) euro) {
  final etichetta = etichettaPicco(s, t);
  final v = s['picco_stagionale'];
  return etichetta == null ? null : '$etichetta: ${euro(v is num ? v : num.parse('$v'))}';
}
