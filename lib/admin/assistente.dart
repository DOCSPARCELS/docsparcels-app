import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../servizi/api.dart';
import '../servizi/biometria.dart';
import '../servizi/misura.dart';
import '../servizi/voce.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import '../widget/misura_scatola.dart';
import '../widget/pulsanti.dart';
import 'testi_admin.dart';

/// Nota 641: icona dell'Assistente nella home dello staff, la mano che tiene il logo, rotonda e senza bordo
class IconaAssistente extends StatelessWidget {
  const IconaAssistente({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: TestiAdmin.t('assistente'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ClipOval(child: Image.asset('assets/immagini/mano.png', width: 38, height: 38, excludeFromSemantics: true)),
        ),
      );
}

class Allegato {
  Allegato(this.nome, this.tipo, this.dati);

  final String nome;
  final String tipo;
  final Uint8List dati;

  bool get immagine => tipo.startsWith('image/');

  /// Solo foto e PDF, riconosciuti dai primi byte (il nome puo' mentire). null = non si puo' allegare
  static Allegato? da(String nome, Uint8List dati) {
    bool comincia(List<int> b, [int da = 0]) =>
        dati.length > da + b.length && [for (var i = 0; i < b.length; i++) dati[da + i] == b[i]].every((x) => x);
    final tipo = comincia([0xFF, 0xD8, 0xFF])
        ? 'image/jpeg'
        : comincia([0x89, 0x50, 0x4E, 0x47])
            ? 'image/png'
            : comincia([0x52, 0x49, 0x46, 0x46]) && comincia([0x57, 0x45, 0x42, 0x50], 8)
                ? 'image/webp'
                : comincia([0x25, 0x50, 0x44, 0x46])
                    ? 'application/pdf'
                    : null;
    return tipo == null ? null : Allegato(nome, tipo, dati);
  }
}

class Battuta {
  Battuta({required this.mia, this.testo = '', this.allegati = const [], this.scheda, this.errore = false});

  final bool mia;
  final String testo;
  final List<Allegato> allegati;
  final Map<String, dynamic>? scheda;
  final bool errore;
}

/// La conversazione resta finche' l'app e' aperta; dopo mezz'ora ferma, o uscendo, se ne comincia un'altra.
class ConversazioneAssistente {
  static int? id;
  static List<Battuta> battute = [];
  static DateTime _ultima = DateTime(2000);

  static void usata() => _ultima = DateTime.now();

  static void azzera() {
    id = null;
    battute = [];
  }

  static void azzeraSeVecchia() {
    if (DateTime.now().difference(_ultima).inMinutes >= 30) azzera();
  }
}

enum _Stato { pronto, ascolta, lavora }

/// Nota 641: l'Assistente del gestionale nell'app. Si scrive, si parla tenendo premuto il microfono, si allega
/// una foto o un file; risponde scritto e a voce. Tutto quello che scrive passa dalla card con Sì e No.
class SchermataAssistente extends StatefulWidget {
  const SchermataAssistente({super.key});

  @override
  State<SchermataAssistente> createState() => _SchermataAssistenteState();
}

class _SchermataAssistenteState extends State<SchermataAssistente> with WidgetsBindingObserver {
  final _testo = TextEditingController();
  final _scorri = ScrollController();
  final _caso = math.Random.secure();
  _Stato _stato = _Stato.pronto;
  String _sentito = '';
  List<Allegato> _allegati = [];

  List<Battuta> get _battute => ConversazioneAssistente.battute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ConversazioneAssistente.azzeraSeVecchia();
    _inFondo();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Voce.unica.zitto();
    if (_stato == _Stato.ascolta) Voce.unica.annulla();
    _testo.dispose();
    _scorri.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) Voce.unica.zitto();
  }

  void _inFondo() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scorri.hasClients) return;
        _scorri.animateTo(_scorri.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  void _avviso(String testo) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(testo)));

  // ------------------------------------------------------------ messaggi

  /// [password]: quella dei costi (nota 655), in un campo a parte della richiesta: non e' un messaggio.
  /// Ritorna il motivo se il gestionale non l'ha accettata.
  Future<String?> _invia({String? testo, String? azione, String? conferma, String? password}) async {
    if (_stato == _Stato.lavora) return null;
    final detto = (testo ?? _testo.text).trim();
    final allegati = azione == null ? _allegati : const <Allegato>[];
    if (detto.isEmpty && allegati.isEmpty && azione == null) return null;
    Voce.unica.zitto();
    final mia = Battuta(mia: true, testo: detto, allegati: allegati);
    setState(() {
      _battute.add(mia);
      if (azione == null) {
        if (testo == null) _testo.clear();
        _allegati = [];
      }
      _stato = _Stato.lavora;
    });
    _inFondo();
    ConversazioneAssistente.usata();
    final turno = List.generate(20, (_) => _caso.nextInt(36).toRadixString(36)).join();
    Battuta risposta;
    var chiediCosti = false;
    try {
      final r = await _manda({
        'conversazione': ConversazioneAssistente.id,
        'turno': turno,
        'testo': detto,
        if (allegati.isNotEmpty) 'allegati': [for (final a in allegati) {'tipo': a.tipo, 'dati': base64Encode(a.dati)}],
        if (azione != null) 'azione': azione,
        if (conferma != null) 'conferma': conferma,
        if (password != null) 'password': password,
      });
      ConversazioneAssistente.id = (r['conversazione'] as num?)?.toInt() ?? ConversazioneAssistente.id;
      chiediCosti = r['chiedi'] == 'costi';
      risposta = Battuta(
          mia: false,
          testo: '${r['testo'] ?? ''}',
          scheda: (r['scheda'] as Map?)?.cast<String, dynamic>(),
          errore: r['errore'] == true);
    } on ErroreApi catch (e) {
      if (password != null && e.codice.startsWith('password_')) {
        _battute.remove(mia);
        if (mounted) setState(() => _stato = _Stato.pronto);
        return e.messaggio ?? TestiAdmin.t('assistente_errore');
      }
      risposta = Battuta(
          mia: false,
          errore: true,
          testo: e.codice == 'rete'
              ? TestiAdmin.t(azione == 'si' ? 'assistente_rete_conferma' : 'errore_rete')
              : e.messaggio ?? TestiAdmin.t('assistente_errore'));
    } catch (_) {
      risposta = Battuta(mia: false, errore: true, testo: TestiAdmin.t('assistente_errore'));
    }
    ConversazioneAssistente.usata();
    _battute.add(risposta);
    if (!mounted) return null;
    setState(() => _stato = _Stato.pronto);
    _inFondo();
    if (chiediCosti) {
      await _sbloccaCosti();
    } else {
      Voce.unica.leggi(risposta.testo);
    }
    return null;
  }

  /// Se la connessione cade mentre l'Assistente lavora non si rimanda il messaggio (potrebbe rifare
  /// un'azione): si chiede al gestionale la risposta di quel turno.
  Future<Map<String, dynamic>> _manda(Map<String, dynamic> dati) async {
    try {
      return await Api.assistente(dati);
    } on ErroreApi catch (e) {
      if (e.codice != 'rete') rethrow;
      for (var i = 0; i < 40 && mounted; i++) {
        await Future<void>.delayed(const Duration(seconds: 3));
        try {
          final r = await Api.assistenteRisposta((dati['conversazione'] as int?) ?? 0, '${dati['turno']}');
          if (r['in_corso'] != true) return r;
        } on ErroreApi catch (e2) {
          if (e2.codice != 'rete') throw e;
        }
      }
      rethrow;
    }
  }

  /// Costi dei fornitori: Face ID (o impronta) oppure la password, a scelta (nota 655)
  Future<void> _sbloccaCosti() async {
    final testi = Testi.di(context);
    final biometria = await Biometria.disponibile();
    String? errore;
    while (mounted) {
      final scelta = await showDialog<({bool biometria, String password})>(
          context: context, builder: (_) => SbloccaCosti(biometria: biometria, errore: errore));
      if (!mounted) return;
      if (scelta == null) break;
      if (scelta.biometria) {
        if (await Biometria.sblocca(testi, motivo: TestiAdmin.t('costi_motivo'))) {
          if (mounted) await _invia(testo: TestiAdmin.t('mostra_costi'), azione: 'costi');
          return;
        }
        errore = Biometria.ultimoErrore;
      } else {
        errore = await _invia(testo: TestiAdmin.t('mostra_costi'), azione: 'costi', password: scelta.password);
        if (errore == null) return;
      }
    }
    if (!mounted) return;
    setState(() => _battute.add(Battuta(mia: false, testo: TestiAdmin.t('costi_senza_sblocco'))));
    _inFondo();
  }

  // ------------------------------------------------------------ voce

  Future<void> _parla() async {
    if (_stato != _Stato.pronto) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _stato = _Stato.ascolta;
      _sentito = '';
    });
    final ascolta = await Voce.unica.ascolta((p) {
      if (mounted && _stato == _Stato.ascolta) setState(() => _sentito = p);
    }, negato: () {
      if (mounted) _avviso(TestiAdmin.t('microfono_negato'));
    });
    if (!ascolta && mounted && _stato == _Stato.ascolta) setState(() => _stato = _Stato.pronto);
  }

  Future<void> _finito() async {
    if (_stato != _Stato.ascolta) return;
    final testo = await Voce.unica.fine();
    if (!mounted || _stato != _Stato.ascolta) return;
    setState(() {
      _stato = _Stato.pronto;
      _sentito = '';
    });
    if (testo.isNotEmpty) await _invia(testo: testo);
  }

  // ------------------------------------------------------------ allegati

  Future<void> _allega() async {
    Voce.unica.zitto();
    final scelta = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (chiave, icona) in const [
            ('allega_scatta', Symbols.photo_camera),
            ('allega_foto', Symbols.photo_library),
            ('allega_file', Symbols.description),
          ])
            ListTile(
                leading: Icon(icona, color: Stile.verdeTesto),
                title: Text(TestiAdmin.t(chiave)),
                onTap: () => Navigator.pop(c, chiave)),
        ]),
      ),
    );
    if (scelta == null || !mounted) return;
    try {
      String nome;
      Uint8List dati;
      if (scelta == 'allega_file') {
        final r = await FilePicker.pickFiles(
            type: FileType.custom, allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'], withData: true);
        final f = r?.files.firstOrNull;
        if (f == null || f.bytes == null) return;
        (nome, dati) = (f.name, f.bytes!);
      } else {
        // 1600 punti bastano per leggere un'etichetta, e il messaggio parte subito anche in strada
        final f = await ImagePicker().pickImage(
            source: scelta == 'allega_foto' ? ImageSource.gallery : ImageSource.camera,
            maxWidth: 1600,
            maxHeight: 1600,
            imageQuality: 85);
        if (f == null) return;
        (nome, dati) = (f.name, await f.readAsBytes());
      }
      if (!mounted) return;
      final a = Allegato.da(nome, dati);
      if (a == null) return _avviso(TestiAdmin.t('allegato_no'));
      if (dati.length > 5 * 1024 * 1024) return _avviso(TestiAdmin.t('allegato_grande'));
      if (_allegati.length >= 3) return _avviso(TestiAdmin.t('allegato_troppi'));
      setState(() => _allegati = [..._allegati, a]);
    } catch (_) {
      if (mounted) _avviso(TestiAdmin.t('allegato_no'));
    }
  }

  // ------------------------------------------------------------ misure

  void _mandaMisure(MisureScatola m) =>
      _invia(testo: 'Misure: ${m.lunghezza} × ${m.larghezza} × ${m.altezza} cm');

  Future<void> _misura() async {
    final m = await misuraScatola(context);
    if (m != null && mounted) _mandaMisure(m);
  }

  Future<void> _scriviMisure() async {
    final m = await showDialog<MisureScatola>(context: context, builder: (_) => const _ScriviMisure());
    if (m != null && mounted) _mandaMisure(m);
  }

  // ------------------------------------------------------------ disegno

  @override
  Widget build(BuildContext context) {
    final lavora = _stato == _Stato.lavora;
    return Scaffold(
      appBar: barraApp(context,
          titolo: TestiAdmin.t('assistente'),
          blu: true,
          sotto: PreferredSize(
            preferredSize: const Size.fromHeight(24),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(56, 0, 16, 10),
              child: Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: switch (_stato) {
                          _Stato.pronto => Stile.verde,
                          _Stato.ascolta => Stile.rosso,
                          _Stato.lavora => Stile.matita,
                        })),
                const SizedBox(width: 6),
                // nota 650: a 320 punti la scritta si rimpicciolisce invece di uscire
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(TestiAdmin.t('assistente_${_stato.name}'),
                        style: const TextStyle(fontSize: 12, color: Color(0xFFC8C8C8))),
                  ),
                ),
              ]),
            ),
          )),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              controller: _scorri,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              children: [
                if (_battute.isEmpty) _fumetto(Battuta(mia: false, testo: TestiAdmin.t('assistente_saluto')), false),
                for (final (i, b) in _battute.indexed) _fumetto(b, i == _battute.length - 1 && !lavora),
                if (_stato == _Stato.ascolta && _sentito.isNotEmpty) _fumetto(Battuta(mia: true, testo: _sentito), false),
                if (lavora)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    ),
                  ),
              ],
            ),
          ),
          _inBasso(),
        ]),
      ),
    );
  }

  Widget _fumetto(Battuta b, bool ultima) {
    final larga = MediaQuery.sizeOf(context).width;
    return Align(
      alignment: b.mia ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: math.min(520, larga * (b.mia ? 0.78 : 0.88))),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: Stile.angoli,
          color: b.mia ? null : (context.temaScuro ? context.colori.fascia : Stile.voceHomeChiaro),
          gradient: b.mia
              ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                  Color.lerp(Stile.verdePulsanti, Colors.white, 0.14)!,
                  Stile.verdePulsanti,
                ])
              : null,
          boxShadow: b.mia
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4, offset: const Offset(0, 2))]
              : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          for (final a in b.allegati)
            Padding(
              padding: EdgeInsets.only(bottom: b.testo.isEmpty ? 0 : 8),
              child: a.immagine
                  ? ClipRRect(
                      borderRadius: Stile.angoli,
                      child: Image.memory(a.dati, width: 200, height: 130, fit: BoxFit.cover, cacheWidth: 600))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Symbols.description, color: Colors.white, size: 20),
                      const SizedBox(width: 6),
                      Flexible(child: Text(a.nome, style: const TextStyle(color: Colors.white, fontSize: 13))),
                    ]),
            ),
          if (b.testo.isNotEmpty)
            SelectableText(b.testo,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    fontWeight: b.mia ? FontWeight.w500 : FontWeight.w400,
                    color: b.mia ? Colors.white : b.errore ? Stile.rosso : context.colori.testo)),
          if (b.scheda != null)
            SchedaAssistente(
              scheda: b.scheda!,
              attiva: ultima,
              conferma: () => _invia(testo: '${b.scheda!['si'] ?? 'Sì'}', azione: 'si', conferma: '${b.scheda!['id']}'),
              rifiuta: () => _invia(testo: '${b.scheda!['no'] ?? 'No'}', azione: 'no', conferma: '${b.scheda!['id']}'),
              misura: _misura,
              scriviMisure: _scriviMisure,
            ),
        ]),
      ),
    );
  }

  Widget _inBasso() {
    final verde = Stile.verdeTesto;
    final ascolta = _stato == _Stato.ascolta, lavora = _stato == _Stato.lavora;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
      decoration: BoxDecoration(color: context.colori.fondo, border: Border(top: BorderSide(color: context.colori.bordo))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_allegati.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final a in _allegati)
                InputChip(
                  avatar: Icon(a.immagine ? Symbols.image : Symbols.description, size: 18, color: verde),
                  label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(a.immagine ? TestiAdmin.t('foto') : a.nome, overflow: TextOverflow.ellipsis)),
                  onDeleted: () => setState(() => _allegati = [..._allegati]..remove(a)),
                ),
            ]),
          ),
        Row(children: [
          IconButton(
              tooltip: TestiAdmin.t('allega'),
              icon: Icon(Symbols.attach_file, color: verde, size: 26),
              onPressed: lavora ? null : _allega),
          Expanded(
            child: TextField(
              controller: _testo,
              minLines: 1,
              maxLines: 4,
              maxLength: 6000,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _invia(),
              style: const TextStyle(fontSize: 15),
              decoration: InputDecoration(
                hintText: TestiAdmin.t('assistente_scrivi'),
                hintStyle: TextStyle(color: Stile.grigio, fontSize: 15),
                counterText: '',
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: _riga(verde),
                enabledBorder: _riga(verde),
                focusedBorder: _riga(verde),
              ),
            ),
          ),
          IconButton(
              tooltip: TestiAdmin.t('invia'),
              icon: Icon(Symbols.send, color: verde, size: 24, fill: 1),
              onPressed: lavora ? null : () => _invia()),
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: TestiAdmin.t('microfono'),
            child: Listener(
              key: const ValueKey('microfono'),
              onPointerDown: (_) => _parla(),
              onPointerUp: (_) => _finito(),
              onPointerCancel: (_) => _finito(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: lavora ? Stile.verdePulsanti.withValues(alpha: 0.45) : Stile.verdePulsanti,
                  boxShadow: [BoxShadow(color: Stile.verde.withValues(alpha: ascolta ? 0.45 : 0.25), spreadRadius: ascolta ? 10 : 6)],
                ),
                child: const Icon(Symbols.mic, color: Colors.white, size: 28, fill: 1),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  static UnderlineInputBorder _riga(Color c) => UnderlineInputBorder(borderSide: BorderSide(color: c, width: 3));
}

/// La card del riepilogo, come quelle delle spedizioni: testata grigia, dati, Sì e No (o le misure)
class SchedaAssistente extends StatelessWidget {
  const SchedaAssistente({
    super.key,
    required this.scheda,
    required this.attiva,
    required this.conferma,
    required this.rifiuta,
    required this.misura,
    required this.scriviMisure,
  });

  final Map<String, dynamic> scheda;

  /// Solo l'ultima card si puo' toccare: le altre sono gia' state decise
  final bool attiva;
  final VoidCallback conferma, rifiuta, misura, scriviMisure;

  @override
  Widget build(BuildContext context) {
    final colori = context.colori;
    final campi = [for (final c in (scheda['campi'] as List? ?? const [])) (c as Map).cast<String, dynamic>()];
    final righe = <Widget>[];
    for (var i = 0; i < campi.length; i++) {
      final due = campi[i]['meta'] == true && i + 1 < campi.length && campi[i + 1]['meta'] == true;
      righe.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _campo(context, campi[i])),
          if (due) ...[const SizedBox(width: 10), Expanded(child: _campo(context, campi[i + 1]))],
        ]),
      ));
      if (due) i++;
    }
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(color: colori.card, border: Border.all(color: colori.bordo), borderRadius: Stile.angoli),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: colori.fascia,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(children: [
            Expanded(child: Text('${scheda['titolo'] ?? ''}', style: TextStyle(fontSize: 13, color: Stile.grigio))),
            const SizedBox(width: 8),
            Text('${scheda['mos'] ?? ''}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: righe),
        ),
        if (attiva) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 10), child: _pulsanti(context)),
      ]),
    );
  }

  Widget _campo(BuildContext context, Map<String, dynamic> c) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${c['etichetta'] ?? ''}', style: TextStyle(fontSize: 11, color: context.colori.grigioLeggero)),
        Text('${c['valore'] ?? ''}',
            style: TextStyle(
                fontSize: 13, height: 1.35, color: c['manca'] == true ? Stile.rossoElimina : context.colori.testo)),
      ]);

  Widget _bordato(String testo, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(42), padding: const EdgeInsets.symmetric(horizontal: 6)),
        onPressed: onTap,
        child: FittedBox(
            child: Text(testo, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w600))),
      );

  Widget _pieno(Widget figlio, VoidCallback onTap, {Color colore = Stile.verdePulsanti}) => PulsanteInRilievo(
        altezza: 42,
        colore: colore,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        onPressed: onTap,
        child: FittedBox(child: figlio),
      );

  Widget _pulsanti(BuildContext context) {
    const stile = TextStyle(fontSize: 13);
    if (scheda['tipo'] == 'misure') {
      return FutureBuilder(
        future: MisuraScatola.stato(),
        builder: (context, s) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (s.data?.disponibile == false)
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(Testi.di(context).t('misura_non_supportata'),
                    style: TextStyle(fontSize: 12, height: 1.35, color: context.colori.testo))),
          Row(children: [
          // dove il telefono non puo' misurare resta solo «Scrivi misure»
          if (s.data?.disponibile == true) ...[
            Expanded(
                child: _pieno(
                    Row(children: [
                      const Icon(Symbols.straighten, size: 18),
                      const SizedBox(width: 6),
                      Text(TestiAdmin.t('misura_la_scatola'), style: stile),
                    ]),
                    misura)),
            const SizedBox(width: 8),
          ],
            Expanded(child: _bordato(TestiAdmin.t('scrivi_misure'), scriviMisure)),
          ]),
        ]),
      );
    }
    return Row(children: [
      Expanded(
          child: _pieno(Text('${scheda['si'] ?? 'Sì'}', style: stile), conferma,
              colore: scheda['elimina'] == true ? Stile.rossoElimina : Stile.verdePulsanti)),
      const SizedBox(width: 8),
      Expanded(child: _bordato('${scheda['no'] ?? 'No'}', rifiuta)),
    ]);
  }
}

/// Nota 655: come vedere i costi dei fornitori. La password sta solo in questo campo protetto: va al
/// gestionale in una voce a parte della richiesta e non compare fra i messaggi.
class SbloccaCosti extends StatefulWidget {
  const SbloccaCosti({super.key, required this.biometria, this.errore});

  /// Il telefono ha Face ID o un'impronta; senza, resta solo la password
  final bool biometria;
  final String? errore;

  @override
  State<SbloccaCosti> createState() => _SbloccaCostiState();
}

class _SbloccaCostiState extends State<SbloccaCosti> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _usa() {
    if (_password.text.trim().isEmpty) return;
    Navigator.pop(context, (biometria: false, password: _password.text));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        scrollable: true,
        title: Text(TestiAdmin.t('costi_titolo'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.errore != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(widget.errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso, fontSize: 14))),
          if (widget.biometria) ...[
            PulsanteInRilievo(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                onPressed: () => Navigator.pop(context, (biometria: true, password: '')),
                child: FittedBox(child: Text(TestiAdmin.t('costi_biometria')))),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(TestiAdmin.t('costi_oppure'), textAlign: TextAlign.center, style: TextStyle(color: Stile.grigio))),
          ],
          TextField(
            controller: _password,
            autofocus: !widget.biometria,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _usa(),
            decoration: InputDecoration(labelText: TestiAdmin.t('costi_password')),
          ),
        ]),
        actions: [
          Row(children: [
            Expanded(
                child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => Navigator.pop(context),
                    child: FittedBox(child: Text(TestiAdmin.t('annulla'))))),
            const SizedBox(width: 12),
            Expanded(
                child: ElevatedButton(
                    onPressed: _usa, child: FittedBox(child: Text(TestiAdmin.t('costi_mostra'))))),
          ]),
        ],
      );
}

class _ScriviMisure extends StatefulWidget {
  const _ScriviMisure();

  @override
  State<_ScriviMisure> createState() => _ScriviMisureState();
}

class _ScriviMisureState extends State<_ScriviMisure> {
  final _campi = [TextEditingController(), TextEditingController(), TextEditingController()];
  bool _manca = false;

  @override
  void dispose() {
    for (final c in _campi) {
      c.dispose();
    }
    super.dispose();
  }

  void _usa() {
    final v = [for (final c in _campi) int.tryParse(c.text.trim()) ?? 0];
    if (v.any((n) => n <= 0)) return setState(() => _manca = true);
    Navigator.pop(context, (lunghezza: v[0], larghezza: v[1], altezza: v[2]));
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return AlertDialog(
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      title: Text(TestiAdmin.t('scrivi_misure'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
      content: Row(children: [
        for (final (i, nome) in const ['lung_cm', 'larg_cm', 'alt_cm'].indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _campi[i],
              autofocus: i == 0,
              keyboardType: TextInputType.number,
              textInputAction: i < 2 ? TextInputAction.next : TextInputAction.done,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
              onSubmitted: i < 2 ? null : (_) => _usa(),
              decoration: InputDecoration(
                  labelText: t.t(nome),
                  isDense: true,
                  errorText: _manca && (int.tryParse(_campi[i].text) ?? 0) <= 0 ? '' : null),
            ),
          ),
        ],
      ]),
      actions: [
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Navigator.pop(context),
                  child: Text(TestiAdmin.t('annulla')))),
          const SizedBox(width: 12),
          Expanded(child: ElevatedButton(onPressed: _usa, child: Text(TestiAdmin.t('invia')))),
        ]),
      ],
    );
  }
}
