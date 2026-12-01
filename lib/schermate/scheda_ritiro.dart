import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/fatture_card.dart';
import 'entrata.dart';

String _testo(dynamic v) => v == null ? '' : '$v'.trim();

/// Stato del ritiro: lo traduce l'app (5 lingue); quello del tracciamento arriva gia' scritto.
String testoStatoRitiro(Testi t, Map<String, dynamic> r) {
  final chiave = _testo(r['stato_chiave']);
  return chiave.isEmpty ? Api.frase(_testo(r['stato'])) : t.t(chiave);
}

Color coloreStatoRitiro(BuildContext context, Map<String, dynamic> r) {
  final valore = int.tryParse(_testo(r['colore']).replaceAll('#', ''), radix: 16);
  final colore = valore == null ? Stile.grigio : Color(0xFF000000 | valore);
  return context.temaScuro ? colore : (Color.lerp(colore, Colors.black, 0.35) ?? colore);
}

/// Nota 434 V50 V35: con [unaRiga] «via · CAP città» (lista ritiri), altrimenti su due righe
String indirizzoRitiro(Map<String, dynamic> r, {bool unaRiga = false}) => [
      Api.nomeProprio(_testo(r['indirizzo'])),
      Api.rigaLuogo(r['cap'], r['citta'], r['provincia']),
    ].where((v) => v.isNotEmpty).join(unaRiga ? ' · ' : '\n');

/// Nota 434 V50 V35: mai tutto maiuscolo; le sigle corte (DHL, UPS, SDA, BRT) restano, FEDEX -> FedEx
String nomeVettore(String grezzo) => grezzo.toLowerCase() == 'fedex'
    ? 'FedEx'
    : grezzo.length <= 3
        ? grezzo.toUpperCase()
        : Api.nomeProprio(grezzo);

/// Scheda di un ritiro (nota 373 V29), aperta dall'elenco «Ritiri».
/// Si mostra subito con i dati dell'elenco; colli, note e stato aggiornato arrivano da
/// GET /cliente/api/ritiri/<id> (nota 373 V30), che vale anche per i ritiri senza spedizione.
/// Le note le ripulisce il server dalle righe interne: qui si mostrano come arrivano.
class SchermataSchedaRitiro extends StatefulWidget {
  const SchermataSchedaRitiro({super.key, required this.ritiro});

  final Map<String, dynamic> ritiro;

  @override
  State<SchermataSchedaRitiro> createState() => _SchermataSchedaRitiroState();
}

class _SchermataSchedaRitiroState extends State<SchermataSchedaRitiro> {
  late Map<String, dynamic> _dati = widget.ritiro;
  List<Map> _colli = [];
  String _note = '';
  bool _attesa = false;

  @override
  void initState() {
    super.initState();
    final id = widget.ritiro['id'];
    if (id is int) {
      _attesa = true;
      _carica(id);
    }
  }

  Future<void> _carica(int id) async {
    try {
      final r = await Api.ritiro(id);
      if (!mounted) return;
      setState(() {
        _dati = {...widget.ritiro, ...r};
        _note = _testo(r['note']);
        _colli = ((r['colli'] as List?) ?? []).whereType<Map>().toList();
      });
    } on ErroreApi catch (e) {
      // se il server non risponde la scheda resta con i dati dell'elenco
      if (e.codice != 'chiave_non_valida') return;
      await Api.esci();
      if (!mounted) return;
      Navigator.of(context)
          .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  static num _valore(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

  static String _numero(num v, String lingua) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
    return lingua == 'en' ? s : s.replaceAll('.', ',');
  }

  /// Nota 434 V50 V35: un collo come «2 kg · 30×20×10 cm» (prima il peso, poi le misure)
  static String _collo(Map c, String lingua) {
    final peso = _valore(c['peso']);
    final misure = [c['lunghezza'], c['larghezza'], c['altezza']].map(_valore).toList();
    return [
      if (peso > 0) '${_numero(peso, lingua)} kg',
      if (misure.every((m) => m > 0)) '${misure.map((m) => _numero(m, lingua)).join('×')} cm',
    ].join(' · ');
  }

  /// Nota 434 V50 V35 (dettaglio_ritiro_V4): titolo col numero di prenotazione; card con giorno e stato
  /// e «Ritiro presso»; card con vettore, colli, peso totale, peso e dimensioni, note ritiro.
  /// Fasce orarie, «Pronto dalle», nome, nazione e telefono non arrivano dal server: non si mostrano.
  /// «Annulla» non c'e' nell'app: non si aggiunge.
  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final r = _dati;
    final prenotazione = _testo(r['prenotazione']);
    final vettore = nomeVettore(_testo(r['vettore']));
    final pesoTotale = _colli.fold<num>(0, (s, c) => s + _valore(c['peso']));
    final colli = [for (final c in _colli) _collo(c, t.lingua)].where((v) => v.isNotEmpty).toList();
    return Scaffold(
      appBar: barraApp(context, titolo: prenotazione.isEmpty ? t.t('ritiro') : '${t.t('ritiro')} $prenotazione'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          CardConFascia(
            sinistra: _testo(r['giorno']),
            destra: StatoCard(testoStatoRitiro(t, r), colore: coloreStatoRitiro(context, r)),
            corpo: EtichettaValore(t.t('ritiri_presso'), indirizzoRitiro(r).split('\n')),
          ),
          const SizedBox(height: 24),
          RiquadroCard(
            child: Column(children: [
              if (vettore.isNotEmpty) RigaCard(t.t('vettore'), vettore),
              if (_colli.isNotEmpty) RigaCard(t.t('colli'), '${_colli.length}'),
              if (pesoTotale > 0) RigaCard(t.t('ritiri_peso_totale'), '${_numero(pesoTotale, t.lingua)} kg'),
              if (colli.isNotEmpty) RigaCard(t.t('ritiri_peso_dimensioni'), colli.join('\n')),
              if (_note.isNotEmpty) RigaCard(t.t('note_ritiro'), _note),
            ]),
          ),
          if (_attesa) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ]),
      ),
    );
  }
}
