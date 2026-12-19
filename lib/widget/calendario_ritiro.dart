import 'package:flutter/material.dart';

import '../testi.dart';

/// Nota 648 V3: il calendario del giorno del ritiro, uguale ovunque (nuova spedizione, prenota ritiro di
/// clienti e staff, richiesta senza account). Il ritiro si prenota al massimo entro 4 giorni lavorativi:
/// i giorni oltre il limite, i festivi, il sabato e la domenica sono grigi. Il server rifiuta comunque.
class CalendarioRitiro {
  static const giorniMassimi = 4;

  static String iso(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static bool lavorativo(DateTime d, Set<String> festivi) => d.weekday <= 5 && !festivi.contains(iso(d));

  /// Il quarto giorno lavorativo dopo oggi, se il server non l'ha mandato
  static String ultimoGiorno(Set<String> festivi, {DateTime? oggi}) {
    var d = oggi ?? DateTime.now();
    for (var contati = 0; contati < giorniMassimi;) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (lavorativo(d, festivi)) contati++;
    }
    return iso(d);
  }

  /// Giorno scelto (AAAA-MM-GG) o null. [primo] e [ultimo] dal server, quando ci sono.
  static Future<String?> scegli(BuildContext context,
      {required String? primo, String? ultimo, required Set<String> festivi, String? attuale}) async {
    final oggi = DateTime.now();
    final inizio = DateTime.tryParse(primo ?? '') ?? DateTime(oggi.year, oggi.month, oggi.day);
    final fine = DateTime.tryParse(ultimo ?? '') ?? DateTime.parse(ultimoGiorno(festivi));
    bool scelta(DateTime d) => !d.isBefore(inizio) && !d.isAfter(fine) && lavorativo(d, festivi);
    // Nota 434 V6: una data fuori dal calendario non deve impedirgli di aprirsi
    var iniziale = DateTime.tryParse(attuale ?? '') ?? inizio;
    if (!scelta(iniziale)) iniziale = inizio;
    while (!scelta(iniziale) && iniziale.isBefore(fine)) {
      iniziale = DateTime(iniziale.year, iniziale.month, iniziale.day + 1);
    }
    if (!scelta(iniziale)) return null;
    final scelto = await showDatePicker(
      context: context,
      helpText: Testi.di(context).t('limite_ritiro'),
      initialDate: iniziale,
      firstDate: inizio,
      // un mese in piu', perche' i giorni oltre il limite si vedano grigi
      lastDate: DateTime(fine.year, fine.month, fine.day + 31),
      selectableDayPredicate: scelta,
    );
    return scelto == null ? null : iso(scelto);
  }
}
