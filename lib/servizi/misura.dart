import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

/// Note 643 e 658: misurare la scatola con la realta' aumentata (ARKit su iPhone, col LiDAR sui modelli Pro;
/// ARCore su Android). La parte del telefono sta in ios/Runner/MisuraScatola.swift e in
/// android/.../MisuraScatola.kt; qui si sa se il telefono puo' farlo e si calcolano le misure.
class MisuraScatola {
  static const _canale = MethodChannel('docsparcels/misura');
  static const tipoVista = 'docsparcels/misura_vista';

  /// Misure piu' grandi di cosi' vengono da un punto toccato male (lo sfondo dietro la scatola)
  static const massimoCm = 400;

  /// Piu' vicino di cosi' la fotocamera non mette a fuoco, piu' lontano sbaglia troppo (metri)
  static const vicinoM = 0.18, lontanoM = 5.0;

  static Future<({bool disponibile, bool lidar})>? _stato;

  /// Il telefono puo' misurare? Dove non puo' le misure si scrivono, e l'app lo dice (nota 658).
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

  /// Centimetri interi, sempre per eccesso (nota 658): 25,2 cm sono 26. Mezzo millimetro e' sotto la
  /// precisione della fotocamera e non fa salire di un centimetro.
  static int centimetri(double metri) => math.max(1, (metri * 100 - 0.05).ceil());

  /// Nota 658, come l'app Misure: dove cade ora il mirino, sapendo i punti gia' segnati.
  /// - primo punto: un angolo in basso, sul piano dove appoggia la scatola;
  /// - secondo e terzo: gli altri angoli in basso, sullo stesso piano. Cosi' conta solo la linea di vista e
  ///   va bene anche una scatola piccola, dove la profondita' della fotocamera sbaglierebbe di piu';
  /// - quarto: in cima allo spigolo che sale dal terzo.
  /// [perche]: il testo da mostrare se qui non si puo' segnare; [punto] puo' esserci lo stesso, per la linea.
  static ({List<double>? punto, String? perche}) mirino(List<List<double>> punti, FotogrammaMisura f) {
    if (!f.segue) return (punto: null, perche: 'misura_muovi');
    if (punti.isEmpty) {
      final s = f.superficie;
      if (s == null) return (punto: null, perche: 'misura_muovi');
      final d = distanza(f.occhio, s);
      return (punto: s, perche: d < vicinoM ? 'misura_vicino' : d > lontanoM ? 'misura_lontano' : null);
    }
    final ultimo = punti.last;
    List<double> punto;
    if (punti.length < 3) {
      final t = f.verso[1] > -0.1 ? -1.0 : (ultimo[1] - f.occhio[1]) / f.verso[1];
      if (t <= 0 || t > lontanoM) return (punto: null, perche: 'misura_dall_alto');
      punto = [f.occhio[0] + f.verso[0] * t, ultimo[1], f.occhio[2] + f.verso[2] * t];
      if (t < vicinoM) return (punto: punto, perche: 'misura_vicino');
      if (punti.length == 2) {
        // la base e' un rettangolo: il secondo lato parte a squadra dal primo
        final ux = ultimo[0] - punti[0][0], uz = ultimo[2] - punti[0][2], u = math.sqrt(ux * ux + uz * uz);
        final vx = punto[0] - ultimo[0], vz = punto[2] - ultimo[2], v = math.sqrt(vx * vx + vz * vz);
        if (v < 0.005) return (punto: punto, perche: 'misura_spostati');
        final lungo = (ux * vx + uz * vz) / u;
        if (lungo.abs() / v > 0.42) return (punto: punto, perche: 'misura_squadra');
        punto = [punto[0] - ux / u * lungo, punto[1], punto[2] - uz / u * lungo];
      }
    } else {
      // il punto della verticale sopra il terzo angolo piu' vicino alla linea di vista
      final b = f.verso[1], denominatore = 1 - b * b;
      if (denominatore < 0.15) return (punto: null, perche: 'misura_di_lato');
      final w = [for (var k = 0; k < 3; k++) f.occhio[k] - ultimo[k]];
      final d = f.verso[0] * w[0] + f.verso[1] * w[1] + f.verso[2] * w[2];
      final su = (w[1] - b * d) / denominatore, avanti = (b * w[1] - d) / denominatore;
      if (avanti <= 0) return (punto: null, perche: 'misura_spigolo');
      punto = [ultimo[0], ultimo[1] + su, ultimo[2]];
      if (avanti < vicinoM) return (punto: punto, perche: 'misura_vicino');
      final fuori = distanza([for (var k = 0; k < 3; k++) f.occhio[k] + f.verso[k] * avanti], punto);
      if (fuori > math.max(0.03, su.abs() * 0.25)) return (punto: punto, perche: 'misura_spigolo');
    }
    final lato = distanza(ultimo, punto);
    return (punto: punto, perche: lato < 0.008 ? 'misura_spostati' : lato * 100 > massimoCm ? 'misura_correggi' : null);
  }

  /// Lunghezza (il lato piu' lungo della base), larghezza e altezza in centimetri interi, dai quattro
  /// angoli seguiti uno dopo l'altro: due lati della base e lo spigolo che sale.
  static ({int lunghezza, int larghezza, int altezza})? misure(List<List<double>> p) {
    if (p.length != 4) return null;
    final base = [centimetri(distanza(p[0], p[1])), centimetri(distanza(p[1], p[2]))]..sort();
    final altezza = centimetri(distanza(p[2], p[3]));
    if (base[1] > massimoCm || altezza > massimoCm) return null;
    return (lunghezza: base[1], larghezza: base[0], altezza: altezza);
  }
}

/// Quello che il telefono manda a ogni fotogramma (metri, y verso l'alto)
class FotogrammaMisura {
  FotogrammaMisura(Map<String, dynamic> d)
      : segue = d['segue'] == true && _numeri(d['matrice']).length == 16,
        matrice = _numeri(d['matrice']),
        occhio = _numeri(d['occhio']),
        verso = _numeri(d['verso']),
        superficie = d['superficie'] == null ? null : _numeri(d['superficie']);

  /// La fotocamera sa dove si trova
  final bool segue;

  /// Dal mondo allo schermo, 16 numeri per colonne
  final List<double> matrice;

  /// La linea di vista del mirino, al centro dello schermo
  final List<double> occhio, verso;

  /// Il piano orizzontale sotto il mirino, se la fotocamera lo vede
  final List<double>? superficie;

  static List<double> _numeri(dynamic v) => [for (final n in (v as List? ?? const [])) (n as num).toDouble()];

  /// Dove si vede un punto del mondo; null = dietro la fotocamera
  Offset? sulloSchermo(List<double> p, Size s) {
    if (!segue) return null;
    double riga(int r) => matrice[r] * p[0] + matrice[4 + r] * p[1] + matrice[8 + r] * p[2] + matrice[12 + r];
    final w = riga(3);
    if (w <= 0.001) return null;
    return Offset((riga(0) / w + 1) / 2 * s.width, (1 - riga(1) / w) / 2 * s.height);
  }
}
