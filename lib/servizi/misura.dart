import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

/// Nota 643: misurare la scatola con la realta' aumentata (ARKit su iPhone, col LiDAR sui modelli Pro;
/// ARCore su Android). La parte del telefono sta in ios/Runner/MisuraScatola.swift e in
/// android/.../MisuraScatola.kt; qui si sa se il telefono puo' farlo e si calcolano le misure.
class MisuraScatola {
  static const _canale = MethodChannel('docsparcels/misura');
  static const tipoVista = 'docsparcels/misura_vista';

  /// Misure piu' grandi di cosi' vengono da un punto toccato male (lo sfondo dietro la scatola)
  static const massimoCm = 400;

  static Future<({bool disponibile, bool lidar})>? _stato;

  /// Il telefono puo' misurare? Dove non puo' il pulsante non compare.
  static Future<({bool disponibile, bool lidar})> stato() => _stato ??= _leggiStato();

  static Future<({bool disponibile, bool lidar})> _leggiStato() async {
    const no = (disponibile: false, lidar: false);
    if (kIsWeb || (defaultTargetPlatform != TargetPlatform.iOS && defaultTargetPlatform != TargetPlatform.android)) {
      return no;
    }
    try {
      final r = await _canale.invokeMapMethod<String, dynamic>('stato');
      return (disponibile: r?['disponibile'] == true, lidar: r?['lidar'] == true);
    } catch (_) {
      _stato = null; // si riprova alla prossima apertura
      return no;
    }
  }

  /// Per i test
  static void dimentica() => _stato = null;

  /// Prima di aprire la fotocamera: 'ok', 'permesso' (fotocamera negata), 'installa' (Android sta
  /// installando i servizi per la realta' aumentata: si riprova tornando nell'app), 'errore'.
  static Future<String> prepara() async {
    try {
      return await _canale.invokeMethod<String>('prepara') ?? 'errore';
    } catch (_) {
      return 'errore';
    }
  }

  static double distanza(List<double> a, List<double> b) =>
      math.sqrt(math.pow(a[0] - b[0], 2) + math.pow(a[1] - b[1], 2) + math.pow(a[2] - b[2], 2));

  /// I tre spigoli della scatola dai quattro angoli toccati (metri, y verso l'alto), in qualunque ordine:
  /// l'angolo comune e' quello da cui gli altri tre partono a squadra.
  /// Ritorna gli indici (comune, altro) e se lo spigolo e' quello verticale; null se gli angoli non tornano.
  static ({int comune, int alto, List<int> base})? spigoli(List<List<double>> p) {
    if (p.length != 4) return null;
    ({int comune, int alto, List<int> base})? scelto;
    var meglio = 0.35; // oltre circa 20 gradi fuori squadra non e' una scatola
    for (var i = 0; i < 4; i++) {
      final altri = [for (var j = 0; j < 4; j++) if (j != i) j];
      final lati = [for (final j in altri) [for (var k = 0; k < 3; k++) p[j][k] - p[i][k]]];
      final lunghi = [for (final l in lati) distanza(l, const [0, 0, 0])];
      if (lunghi.any((l) => l < 0.01)) continue;
      var storto = 0.0;
      for (final (a, b) in const [(0, 1), (0, 2), (1, 2)]) {
        final s = lati[a][0] * lati[b][0] + lati[a][1] * lati[b][1] + lati[a][2] * lati[b][2];
        storto = math.max(storto, (s / (lunghi[a] * lunghi[b])).abs());
      }
      if (storto >= meglio) continue;
      var alto = 0;
      for (var k = 1; k < 3; k++) {
        if (lati[k][1].abs() / lunghi[k] > lati[alto][1].abs() / lunghi[alto]) alto = k;
      }
      meglio = storto;
      scelto = (comune: i, alto: altri[alto], base: [for (final j in altri) if (j != altri[alto]) j]);
    }
    return scelto;
  }

  /// Lunghezza (il lato piu' lungo della base), larghezza e altezza in centimetri interi.
  static ({int lunghezza, int larghezza, int altezza})? misure(List<List<double>> p) {
    final s = spigoli(p);
    if (s == null) return null;
    int cm(int j) => math.max(1, (distanza(p[s.comune], p[j]) * 100).round());
    final base = [cm(s.base[0]), cm(s.base[1])]..sort();
    final altezza = cm(s.alto);
    if (base[1] > massimoCm || altezza > massimoCm) return null;
    return (lunghezza: base[1], larghezza: base[0], altezza: altezza);
  }
}
