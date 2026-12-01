import 'package:flutter/material.dart';

import '../stile.dart';
import 'pulsanti.dart';

/// Nota 434 V50 V35: card di un servizio, la stessa per le tariffe del preventivo e per i servizi
/// della nuova spedizione. A sinistra la barretta larga (36 px) del colore del servizio, sfumata
/// verso la card; nome (14 px), a destra il prezzo verde e «IVA incl.». Toccata: bordo di 2 px
/// del colore del servizio e in basso a destra «Spedisci» col fondo del colore, in rilievo.
/// Niente riga «Consegna in …» (decisione V21).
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
  });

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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: context.colori.card,
        shape: RoundedRectangleBorder(
          borderRadius: Stile.angoli,
          side: BorderSide(color: scelto ? colore : context.colori.bordo, width: scelto ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // barretta del colore, piena a sinistra e sfumata verso la card, alta quanto la card
              Container(
                width: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colore, colore, colore.withValues(alpha: 0)],
                    stops: const [0, 0.45, 1],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      Expanded(
                        child: Row(children: [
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
                      ),
                      const SizedBox(width: 8),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                        Text(prezzo,
                            style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 16)),
                        if (testoIva != null) Text(testoIva!, style: TextStyle(color: tenue, fontSize: 12)),
                      ]),
                    ]),
                    if (scelto) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PulsanteInRilievo(
                          onPressed: onSpedisci,
                          colore: colore,
                          altezza: 38,
                          larghezza: 112,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(testoSpedisci, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
    );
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
          onTap: () => onScelta(lato),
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
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(valore),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Radio<T>(
              value: valore,
              groupValue: gruppo,
              onChanged: onChanged,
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

/// Nota 434 V50 V35: decorazione delle quattro caselle di peso e misure su una riga: margini interni
/// piu' stretti, cosi' l'etichetta («Lung. cm») sul bordo non si taglia
InputDecoration servizioDecorazioneMisura(InputDecoration base) =>
    base.copyWith(contentPadding: const EdgeInsets.fromLTRB(8, 14, 4, 12));
