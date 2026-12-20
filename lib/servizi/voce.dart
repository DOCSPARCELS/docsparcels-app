import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'api.dart';

/// Nota 641: voce dell'Assistente, solo con i servizi gratuiti del telefono (ascolto di Apple o Google,
/// lettura con le voci italiane installate). Le voci di Siri («Voce 1, 2, 3…») Apple non le da' alle app:
/// si usa la migliore voce italiana che il telefono mette a disposizione.
/// Nota 668: prima la voce naturale di Google del gestionale (la stessa dell'agente vocale); se non arriva
/// (rete, switch spento, servizio non raggiungibile) quella del telefono.
class Voce {
  Voce._();

  static final Voce unica = Voce._();

  final _ascolto = SpeechToText();
  final _lettura = FlutterTts();
  AudioPlayer? _lettore; // creato alla prima voce naturale (nelle prove il lettore non c'e')
  int _giro = 0; // ogni lettura nuova o «zitto» fa scadere la voce che sta ancora arrivando
  bool _letturaPronta = false;
  bool _premuto = false;
  String _sentito = '';
  Completer<void>? _finale;

  /// Comincia ad ascoltare (dito sul microfono). [parole] riceve il testo mentre si parla.
  /// false = microfono o riconoscimento non permessi, oppure dito gia' alzato.
  Future<bool> ascolta(void Function(String) parole, {void Function()? negato}) async {
    _premuto = true;
    _sentito = '';
    await zitto();
    var pronto = false;
    try {
      pronto = await _ascolto.initialize(onError: _errore, onStatus: _stato);
    } catch (_) {}
    if (!pronto) {
      negato?.call();
      return false;
    }
    // la prima volta il telefono chiede il permesso: intanto il dito si e' alzato
    if (!_premuto) return false;
    _finale = Completer<void>();
    try {
      await _ascolto.listen(
        onResult: (r) {
          _sentito = r.recognizedWords;
          parole(_sentito);
          if (r.finalResult) _chiudi();
        },
        listenOptions: SpeechListenOptions(
          localeId: 'it_IT',
          listenMode: ListenMode.dictation,
          autoPunctuation: true,
          cancelOnError: true,
          listenFor: const Duration(seconds: 55),
          pauseFor: const Duration(seconds: 20),
          contextualPhrases: const ['MOS', 'AWB', 'MondoSpedizioni', 'BRT', 'DHL', 'UPS', 'FedEx', 'SDA', "Doc's & Parcels"],
        ),
      );
      return true;
    } catch (_) {
      _chiudi();
      return false;
    }
  }

  /// Dito alzato: aspetta le ultime parole e ritorna il testo ('' se non si e' sentito niente).
  Future<String> fine() async {
    _premuto = false;
    final finale = _finale;
    if (finale == null) return '';
    try {
      await _ascolto.stop();
    } catch (_) {}
    await finale.future.timeout(const Duration(milliseconds: 2500), onTimeout: () {});
    _finale = null;
    return _sentito.trim();
  }

  Future<void> annulla() async {
    _premuto = false;
    _finale = null;
    try {
      await _ascolto.cancel();
    } catch (_) {}
  }

  void _chiudi() {
    final f = _finale;
    if (f != null && !f.isCompleted) f.complete();
  }

  void _errore(SpeechRecognitionError e) => _chiudi();

  void _stato(String s) {
    if (s == SpeechToText.doneStatus) _chiudi();
  }

  // ------------------------------------------------------------ lettura

  /// Fra le voci del telefono la migliore in italiano: premium, poi migliorata, poi le altre.
  /// A parita' di qualita' una che funziona anche senza rete. null = nessuna voce italiana.
  @visibleForTesting
  static Map<String, String>? migliore(List<dynamic> voci) {
    const punti = {'premium': 5, 'very high': 5, 'enhanced': 4, 'high': 4, 'normal': 2, 'default': 2, 'low': 1};
    Map<String, String>? scelta;
    var meglio = -1.0;
    for (final v in voci.whereType<Map>()) {
      final voce = {for (final e in v.entries) '${e.key}': '${e.value ?? ''}'};
      final lingua = (voce['locale'] ?? '').toLowerCase().replaceAll('_', '-');
      if (lingua != 'it' && !lingua.startsWith('it-')) continue;
      final id = (voce['identifier'] ?? '').toLowerCase();
      var p = (punti[voce['quality']] ?? 2).toDouble();
      if (id.contains('eloquence')) p = 0; // le voci robotiche di accessibilita'
      if (voce['network_required'] == '1') p -= 0.5;
      if ((voce['features'] ?? '').contains('notInstalled')) p = -0.5;
      if (p > meglio) {
        meglio = p;
        scelta = voce;
      }
    }
    return scelta;
  }

  Future<void> _prepara() async {
    if (_letturaPronta) return;
    await _lettura.setLanguage('it-IT');
    final voce = migliore((await _lettura.getVoices as List?) ?? const []);
    if (voce != null) {
      await _lettura.setVoice({
        'name': voce['name'] ?? '',
        'locale': voce['locale'] ?? 'it-IT',
        if ((voce['identifier'] ?? '').isNotEmpty) 'identifier': voce['identifier']!,
      });
    }
    await _lettura.setSpeechRate(0.5);
    _letturaPronta = true;
  }

  /// Legge la risposta. Se la voce non c'e' resta il testo scritto.
  Future<void> leggi(String testo) async {
    if (testo.trim().isEmpty) return;
    final giro = ++_giro;
    await zitto(giro: giro);
    if (await _naturale(perLaVoce(testo), giro) || giro != _giro) return;
    try {
      await _prepara();
      // dopo l'ascolto l'iPhone manderebbe la voce nell'altoparlante dell'orecchio
      await _lettura.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback, [IosTextToSpeechAudioCategoryOptions.duckOthers]);
      await _lettura.stop();
      await _lettura.speak(perLaVoce(testo));
    } catch (_) {}
  }

  /// La voce di Google dal gestionale. true = la sta leggendo.
  Future<bool> _naturale(String testo, int giro) async {
    try {
      final audio = await Api.assistenteVoce(testo);
      if (audio == null || audio.isEmpty || giro != _giro) return false;
      final file = File('${(await getTemporaryDirectory()).path}/assistente_voce.mp3');
      await file.writeAsBytes(base64Decode(audio), flush: true);
      if (giro != _giro) return false;
      // dopo l'ascolto l'iPhone manderebbe la voce nell'altoparlante dell'orecchio
      final lettore = _lettore ??= AudioPlayer();
      await lettore.setAudioContext(AudioContext(
          iOS: AudioContextIOS(category: AVAudioSessionCategory.playback, options: const {AVAudioSessionOptions.duckOthers})));
      await lettore.play(DeviceFileSource(file.path));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> zitto({int? giro}) async {
    if (giro == null) _giro++;
    try {
      await _lettore?.stop();
    } catch (_) {}
    try {
      await _lettura.stop();
    } catch (_) {}
  }

  /// Date e importi come si dicono: «21.12.26» → «21 dicembre», «€ 25,49» → «25 euro e 49».
  @visibleForTesting
  static String perLaVoce(String testo) {
    const mesi = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre',
      'ottobre', 'novembre', 'dicembre'];
    var s = testo.replaceAllMapped(RegExp(r'\b(\d{1,2})\.(\d{2})\.(\d{2})\b'), (m) {
      final mese = int.parse(m[2]!);
      return mese >= 1 && mese <= 12 ? '${int.parse(m[1]!)} ${mesi[mese - 1]}' : m[0]!;
    });
    String euro(String intero, String? cent) {
      final numero = intero.replaceAll('.', '');
      return cent == null || cent == '00' ? '$numero euro' : '$numero euro e ${int.parse(cent)}';
    }

    s = s.replaceAllMapped(RegExp(r'€\s?(\d[\d.]*)(?:,(\d{2}))?'), (m) => euro(m[1]!, m[2]));
    s = s.replaceAllMapped(RegExp(r'(\d[\d.]*)(?:,(\d{2}))?\s?€'), (m) => euro(m[1]!, m[2]));
    return s.replaceAll(RegExp(r'[*_#`]'), '');
  }
}
