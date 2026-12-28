import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../admin/testi_admin.dart';
import '../servizi/api.dart';
import '../widget/un_tocco.dart';
import '../widget/condividi_tracciamento.dart';
import '../widget/elimina_spedizione.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../widget/barra.dart';
import '../testi.dart';
import 'entrata.dart';
import 'pagamenti_fatture.dart';
import 'profilo.dart';
import '../widget/striscia_servizio.dart';
import '../widget/pulsanti.dart';
import '../widget/spedizioni_card.dart';
import '../admin/barra_staff.dart';
import '../admin/fornitori.dart';
import '../admin/modifica_incompleta.dart';
import '../admin/pagamento_staff.dart';

/// Dettaglio di una spedizione (nota 368): stato, percorso, colli, totale, passaggi del
/// tracciamento e documenti. Si apre dall'elenco e toccando una notifica.
class SchermataDettaglioSpedizione extends StatefulWidget {
  const SchermataDettaglioSpedizione(
      {super.key, required this.id, this.vecchia = false, this.richiesta = false, this.apriFornitori = false});

  final int id;

  /// Nota 632: appena aperta (richiesta dal sito appena confermata) si va alle card dei fornitori
  final bool apriFornitori;

  /// Nota 510 V8: solo staff, richiesta dal modulo pubblico (non e' ancora una spedizione)
  final bool richiesta;

  /// Spedizione del gestionale precedente: niente tracciamento ne' documenti dal nuovo
  final bool vecchia;

  @override
  State<SchermataDettaglioSpedizione> createState() => _SchermataDettaglioSpedizioneState();
}

class _SchermataDettaglioSpedizioneState extends State<SchermataDettaglioSpedizione> with UnTocco<SchermataDettaglioSpedizione> {
  Map<String, dynamic>? _sped;
  List<Map<String, String>> _passaggi = [];
  List<Map<String, String>> _documenti = [];
  bool _attesa = true;
  String? _errore;
  String? _scaricando;

  @override
  void initState() {
    super.initState();
    _carica().then((_) {
      // Nota 632: la richiesta confermata dall'app continua subito con i fornitori (Calcola, Salva, Genera)
      if (widget.apriFornitori && mounted && _sped != null) {
        _ricalcolaServizi = true;
        _apriFornitori(_sped!);
      }
    });
    // Nota 392 V2: aprendo la spedizione le sue notifiche diventano lette, anche sul sito
    if (!widget.vecchia && !Api.staff) Notifiche.segnaLette(spedizioneId: widget.id);
  }

  Testi get _t => Testi.di(context);

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final sped = await Api.spedizione(widget.id, vecchia: widget.vecchia, richiesta: widget.richiesta);
      var passaggi = <Map<String, String>>[];
      var documenti = <Map<String, String>>[];
      if (!widget.vecchia && !widget.richiesta) {
        // tracciamento e documenti non devono far sparire il resto se non rispondono
        try {
          passaggi = await Api.tracciamento(widget.id);
        } on ErroreApi catch (e) {
          if (e.codice == 'chiave_non_valida') rethrow;
        }
        try {
          documenti = await Api.documenti(widget.id);
        } on ErroreApi catch (e) {
          if (e.codice == 'chiave_non_valida') rethrow;
        }
      }
      if (passaggi.isEmpty) passaggi = _dalloStorico(sped['storico']);
      // Nota 434 V6: spedizione in attesa di pagamento, come nell'elenco (stessa lettura)
      Map<String, dynamic>? daPagare;
      // i pagamenti aperti sono del cliente: lo staff non li legge
      if (!widget.vecchia && !Api.staff) {
        try {
          final aperti = await Api.pagamentiAperti();
          daPagare = ((aperti['spedizioni'] as List?) ?? [])
              .cast<Map<String, dynamic>>()
              .where((s) => s['id'] == widget.id)
              .firstOrNull;
        } on ErroreApi catch (e) {
          if (e.codice == 'chiave_non_valida') rethrow;
        }
      }
      if (!mounted) return;
      setState(() {
        _daPagare = daPagare;
        _sped = sped;
        _passaggi = passaggi;
        _documenti = documenti;
      });
    } on ErroreApi catch (e) {
      if (e.codice == 'chiave_non_valida') {
        await Api.esci();
        if (!mounted) return;
        Navigator.of(context)
            .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
        return;
      }
      if (mounted) {
        setState(() => _errore = e.stato == 404 ? _t.t('spedizione_non_trovata') : (e.messaggio ?? _t.errore(e.codice)));
      }
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Storico salvato con la spedizione (gestionale precedente), stessa forma dei passaggi
  static List<Map<String, String>> _dalloStorico(dynamic storico) {
    if (storico is! List) return [];
    String testo(dynamic v) => v == null ? '' : '$v'.trim();
    return [
      for (final e in storico.whereType<Map>())
        {
          'data': Api.dataBreve(testo(e['data'] ?? e['date'])),
          'ora': testo(e['ora'] ?? e['time']),
          'testo': Api.frase(testo(
              e['commento_personalizzato'] ?? e['commento'] ?? e['descrizione'] ?? e['description'] ?? e['stato'])),
          'luogo': Api.nomeProprio(testo(e['location'] ?? e['luogo'] ?? e['city'])),
        }
    ];
  }

  Future<void> _apriDocumento(Map<String, String> d) async {
    final url = d['url'] ?? '';
    if (url.isEmpty || _scaricando != null) return;
    setState(() => _scaricando = url);
    try {
      final byte = await Api.scarica(url);
      final cartella = await getTemporaryDirectory();
      var nome = Uri.parse(Api.indirizzo(url)).pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => 'documento');
      if (!nome.contains('.')) nome = '$nome.pdf';
      final file = File('${cartella.path}/${widget.id}_$nome');
      await file.writeAsBytes(byte, flush: true);
      final esito = await OpenFilex.open(file.path);
      if (esito.type != ResultType.done && mounted) _avviso(_t.t('documento_non_apribile'));
    } on ErroreApi catch (e) {
      if (mounted) _avviso(e.codice == 'documento_non_disponibile' ? _t.t('documento_non_disponibile') : _t.errore(e.codice));
    } catch (_) {
      if (mounted) _avviso(_t.t('documento_non_apribile'));
    } finally {
      if (mounted) setState(() => _scaricando = null);
    }
  }

  /// Nota 373 V8: «Invia etichetta» per chiunque veda la spedizione (se l'etichetta c'e').
  /// Si sceglie WhatsApp o email; numero ed email sono quelli del mittente, modificabili.
  /// Stesse funzioni della nota 368 (link all'etichetta che non scade).
  Future<void> _inviaEtichetta() async {
    final t = _t;
    final scelta = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
            child: Text(t.t('invia_etichetta_testo'), textAlign: TextAlign.center,
                style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ),
          ListTile(
            leading: const Icon(Icons.chat_outlined, color: Stile.verde),
            title: Text(t.t('whatsapp')),
            onTap: () => Navigator.pop(c, 'whatsapp'),
          ),
          ListTile(
            leading: const Icon(Icons.email_outlined, color: Stile.verde),
            title: Text(t.t('invia_per_email')),
            onTap: () => Navigator.pop(c, 'email'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!mounted || scelta == null) return;
    final mitt = (_sped?['mitt'] as Map?) ?? {};
    final perEmail = scelta == 'email';
    final iniziale = perEmail
        ? '${mitt['email'] ?? ''}'.trim().toLowerCase()
        : (_sped?['whatsapp_mittente'] != null ? '+${_sped!['whatsapp_mittente']}' : '${mitt['telefono'] ?? ''}'.trim());
    final valore = await _chiediRecapito(
      titolo: t.t('invia_etichetta'),
      etichetta: perEmail ? t.t('email_mittente') : t.t('numero_whatsapp'),
      iniziale: iniziale,
      tastiera: perEmail ? TextInputType.emailAddress : TextInputType.phone,
      pulsante: perEmail ? t.t('invia') : t.t('apri_whatsapp'),
    );
    if (!mounted || valore == null) return;
    if (perEmail) {
      final email = valore.toLowerCase();
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
        _avviso(t.t('email_non_valida'));
        return;
      }
      setState(() => _scaricando = 'etichetta');
      try {
        final r = await Api.etichettaAlMittente(widget.id, 'email', email: email);
        if (mounted) _avviso('${r['messaggio'] ?? t.t('etichetta_inviata')}');
      } on ErroreApi catch (e) {
        if (mounted) _avviso(e.messaggio ?? t.errore(e.codice));
      } finally {
        if (mounted) setState(() => _scaricando = null);
      }
      return;
    }
    setState(() => _scaricando = 'etichetta');
    try {
      final r = await Api.etichettaAlMittente(widget.id, 'whatsapp', telefono: valore.isEmpty ? null : valore);
      final indirizzo = '${r['whatsapp'] ?? ''}';
      var aperto = false;
      if (indirizzo.isNotEmpty) {
        try {
          aperto = await launchUrl(Uri.parse(indirizzo), mode: LaunchMode.externalApplication);
        } catch (_) {}
      }
      if (!aperto && mounted) {
        // senza numero valido (o senza WhatsApp): testo con il link condiviso dal telefono
        final scatola = context.findRenderObject() as RenderBox?;
        final zona = scatola == null ? null : scatola.localToGlobal(Offset.zero) & scatola.size;
        await Share.share('${r['testo'] ?? r['link'] ?? ''}', sharePositionOrigin: zona);
      }
    } on ErroreApi catch (e) {
      if (mounted) _avviso(e.messaggio ?? t.errore(e.codice));
    } finally {
      if (mounted) setState(() => _scaricando = null);
    }
  }

  Future<String?> _chiediRecapito(
      {required String titolo,
      required String etichetta,
      required String iniziale,
      required TextInputType tastiera,
      required String pulsante}) async {
    final t = _t;
    final campo = TextEditingController(text: iniziale);
    final valore = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(titolo, textAlign: TextAlign.center),
        content: TextField(
          controller: campo,
          keyboardType: tastiera,
          autofocus: campo.text.isEmpty,
          decoration: InputDecoration(labelText: etichetta),
        ),
        actions: [
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c), child: Text(t.t('annulla')))),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, campo.text.trim()), child: Text(pulsante))),
          ]),
        ],
      ),
    );
    // il campo si libera solo a finestra chiusa del tutto (durante l'animazione di uscita e' ancora in uso)
    Future.delayed(const Duration(seconds: 1), campo.dispose);
    return valore;
  }

  void _avviso(String testo) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo, textAlign: TextAlign.center)));
  }

  /// MOS a gruppi: 5557171 -> 555 7171
  static String _mosGruppi(int mos) {
    final s = '$mos';
    return s.length == 7 ? '${s.substring(0, 3)} ${s.substring(3)}' : s;
  }


  String _nomeDocumento(Map<String, String> d) {
    final nome = (d['nome'] ?? '').trim();
    switch (d['tipo']) {
      case 'awb':
        return _t.t('doc_etichetta');
      case 'proforma':
        return _t.t('doc_proforma');
      case 'reso':
        return _t.t('doc_reso');
      default:
        return nome.isNotEmpty ? nome : _t.t('doc_allegato');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    // Nota 434 V4: richiesta di eliminazione partita da qui, tornando la lista si rilegge
    return PopScope(
      canPop: !_cambiata,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) {
          _cambiata = false;
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
      // Nota 434 V50 V35: numero nel titolo, «Spedizione 555 6017»
      // Nota 434 V50 V36: tolto «Aggiorna» (tagliava il titolo); si aggiorna tirando giu' la pagina
      appBar: barraApp(context,
          // Nota 530 V2: nel titolo solo «Spedizione»; il MOS sta al centro del riquadro grigio in alto
          titolo: t.t('home_spedizione'),
          // Nota 510 V3: la lente Trova in tutte le schermate dello staff
          azioni: Api.staff ? const [LenteTrova()] : null),
      body: SafeArea(
        child: _attesa
            ? const Center(child: CircularProgressIndicator())
            : _errore != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_errore!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        OutlinedButton(onPressed: _carica, child: Text(t.t('riprova'))),
                      ]),
                    ),
                  )
                : RefreshIndicator(onRefresh: _carica, child: _contenuto(t)),
      ),
    ));
  }

  /// Nota 434 V4: «Elimina» nella scheda, con le regole dello scorrimento nella lista (nota 406)
  bool _cambiata = false;

  /// Nota 434 V6: richiesta di pagamento aperta per questa spedizione (null = niente da pagare)
  Map<String, dynamic>? _daPagare;

  Future<void> _paga() async {
    final metodi = (((_daPagare?['pagamento'] as Map?)?['metodi'] as List?) ?? ['carta', 'bonifico']).cast<String>();
    final cambiato = await pagaCon(context, metodi, (m) => Api.pagaSpedizione(widget.id, m));
    if (cambiato && mounted) {
      _cambiata = true;
      _carica();
    }
  }

  Future<void> _eliminaDaScheda() async {
    final s = _sped ?? {};
    final azione = s['elimina'] as String?;
    if (azione == null) return;
    final testi = (s['testi_eliminazione'] as Map?)?.cast<String, dynamic>() ?? {};
    final esito = await eliminaSpedizione(context, widget.id, azione, testi);
    if (!mounted) return;
    if (esito == EsitoEliminazione.eliminata) {
      Navigator.of(context).pop(true);
      return;
    }
    if (esito == EsitoEliminazione.richiestaInviata) {
      _cambiata = true;
      setState(() => segnaRichiestaEliminazione(s));
    }
  }

  /// Colore dello stato (campo 'colore_stato' dell'anteprima): ora serve solo al pallino del tracciamento
  Color _coloreStato(Map<String, dynamic> s) {
    if (s['generata'] == false) return context.temaScuro ? const Color(0xFFFF9800) : const Color(0xFFB36A00);
    return spedizioniColore(s['colore_stato']) ??
        (s['consegnata'] == true ? Stile.verdeTesto : context.colori.testo);
  }

  /// Nota 434 V50 V35: come dettaglio_spedizione_V5.png. Card con data e stato + Da e A, card dei dati,
  /// pulsanti Invia / Etichetta / Elimina su una riga, tracciamento in fondo. Le parti che c'erano gia'
  /// (Paga, punti, ritiro, altri documenti) restano, nello stesso stile.
  Widget _contenuto(Testi t) {
    final s = _sped ?? {};
    final elimina = !widget.vecchia && s['elimina'] != null && s['eliminazione_richiesta'] != true;
    final testiElim = (s['testi_eliminazione'] as Map?) ?? {};
    final totale = s['totale'] as num?;
    final colli = ((s['colli'] as List?) ?? []).whereType<Map>().toList();
    // Nota 434 V50 V41 V2: peso REALE = somma dei pesi dei colli, mai il peso tassato;
    // se un collo non ha il peso, il totale non si mostra
    num? n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');
    final pesiColli = [for (final c in colli) n(c['peso'])];
    final peso = colli.isNotEmpty && pesiColli.every((p) => p != null && p > 0)
        ? pesiColli.fold<num>(0, (a, p) => a + p!)
        : null;
    final etichetta = _documenti.where((d) => d['tipo'] == 'awb').firstOrNull;
    // l'etichetta ha gia' il suo pulsante: nell'elenco restano gli altri documenti
    final altri = _documenti.where((d) => d['tipo'] != 'awb').toList();
    final invia = s['invia_etichetta_mittente'] == true;
    final coloreStato = _coloreStato(s);
    final punti = s['punti'] is Map
        ? [
            _punto(t.t('punto_partenza'), (s['punti'] as Map)['mittente'], 'mittente', s),
            _punto(t.t('punto_arrivo'), (s['punti'] as Map)['destinazione'], 'destinazione', s),
          ].whereType<Widget>().toList()
        : <Widget>[];
    final servizio = '${s['servizio'] ?? ''}'.trim();
    final vettore = '${s['vettore'] ?? ''}'.trim();
    // Nota 434 V50 V41 V2: un collo = «Peso» e «Dimensioni» (solo misure); piu' colli = «Peso totale»
    // e «Peso e dimensioni» (peso e misure di ognuno)
    final unCollo = colli.length == 1;
    final misure = [for (final c in colli) _misureCollo(c, t.lingua, conPeso: !unCollo)]
        .where((m) => m.isNotEmpty)
        .toList();
    final pulsanti = <Widget>[
      if (!widget.vecchia && invia)
        PulsanteInRilievo(
          altezza: 44,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: _scaricando == null ? _inviaEtichetta : null,
          child: _etichettaPulsante(
              _scaricando == 'etichetta'
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_outlined, size: 20),
              t.t('invia')),
        ),
      if (!widget.vecchia && etichetta != null) _pulsanteEtichetta(t, etichetta),
      // Compare solo se il server lo permette: bozze e spedizioni non ancora partite
      if (elimina)
        PulsanteInRilievo(
          altezza: 44,
          colore: Stile.cestino,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: _scaricando == null ? _eliminaDaScheda : null,
          child: _etichettaPulsante(const Icon(Icons.delete_outline, size: 20), t.t('elimina')),
        ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        // Nota 434 V6: «Paga» anche qui, non solo nell'elenco
        if (_daPagare != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Stile.verdePulsanti,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.payment, size: 20),
              label: Text('${t.t('paga')} ${SchermataProfiloState.euro((_daPagare!['importo'] as num?) ?? 0, t.lingua)}'),
              onPressed: occupato ? null : () => unTocco(_paga),
            ),
          ),
        if (s['ruolo'] == 'mittente')
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Stile.verde.withValues(alpha: 0.10),
              border: const Border(left: BorderSide(color: Stile.verde, width: 4)),
              borderRadius: Stile.angoli,
            ),
            child: Text(t.t('solo_mittente'), style: const TextStyle(fontSize: 13)),
          ),
        // 1. data e stato, Da e A
        SpedizioniCard(
          // Nota 434 V50 V40 V2: niente stato in alto (sotto c'e' gia' il tracciamento)
          // Nota 530 V2: data a sinistra e MOS a gruppi al centro
          fascia: SpedizioniFascia(data: '${s['data'] ?? ''}', numero: _mosGruppi(widget.id)),
          // Nota 652: «Richiesta eliminazione» come nelle card degli elenchi, finche' l'ufficio non decide
          piede: s['eliminazione_richiesta'] == true
              ? SpedizioniStato(
                  stato: statoRichiestaEliminazione(t, testiElim),
                  colore: context.temaScuro ? const Color(0xFFFF9800) : const Color(0xFFB36A00))
              : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _modificabile(s, 'mitt', _persona(t.t('home_da'), s['mitt']))),
              const SizedBox(width: 12),
              Expanded(child: _modificabile(s, 'dest', _persona(t.t('home_a'), s['dest']))),
            ]),
          ),
        ),
        // 24.11.26: punti scelti (Home to Point, Point to Point...)
        if (punti.isNotEmpty) ...[
          const SizedBox(height: 16),
          SpedizioniCard(
            fascia: null,
            // Nota 510 V27: ogni punto leggibile, su righe sue, allineato come «Da» e «A»
            child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, p) in punti.indexed) ...[if (i > 0) const SizedBox(height: 14), p],
                ])),
          ),
        ],
        const SizedBox(height: 16),
        // 2. dati della spedizione
        SpedizioniCard(
          fascia: null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(children: [
              // nota 373 V23: sempre presente, «-» finche' la spedizione non ha un corriere
              // Nota 510 V26: niente piu' riga «Fornitori»: lo staff apre le card dei fornitori
              // toccando la riga del servizio, con la freccia (il cliente no)
              _rigaServizio(
                  s,
                  _voce(
                      t.t('servizio'),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Flexible(
                          child: servizio.isEmpty && vettore.isEmpty
                              ? _valore('-')
                              : SpedizioniServizio(
                                  servizio: servizio,
                                  vettore: vettore,
                                  colore: StrisciaServizio.daTesto(s['colore_servizio']),
                                  grassetto: true,
                                  aDestra: true,
                                ),
                        ),
                        if (s['staff'] is Map) const Icon(Icons.chevron_right, color: Stile.verde, size: 20),
                      ]))),
              _riga(t.t('lettera_vettura'), '${s['awb'] ?? ''}'),
              _riga(t.t('contenuto'), Api.frase('${s['descrizione'] ?? ''}'.trim())),
              _modificabile(
                  s,
                  'colli',
                  Column(children: [
                    _riga(t.t('colli_titolo'), colli.isEmpty ? '' : '${colli.length}'),
                    _riga(t.t(unCollo ? 'peso_reale' : 'peso_totale'),
                        peso != null && peso > 0 ? '${_numero(peso, t.lingua)} kg' : ''),
                    if (misure.isNotEmpty) _riga(t.t(unCollo ? 'dimensioni' : 'peso_dimensioni'), misure.join('\n')),
                  ])),
              if (totale != null)
                _voce(
                    t.t('importo'),
                    Text(SchermataProfiloState.euro(totale, t.lingua),
                        style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 15))),
            ]),
          ),
        ),
        // Nota 373 V18: ritiro prenotato (o chiesto) con la spedizione
        if (s['ritiro'] is Map) ...[
          const SizedBox(height: 16),
          SpedizioniCard(
            fascia: null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _titolo(t.t('ritiro')),
                ..._righeRitiro(t, (s['ritiro'] as Map).cast<String, dynamic>()),
              ]),
            ),
          ),
        ],
        // 3. pulsanti su una riga
        if (pulsanti.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(children: [
            for (var i = 0; i < pulsanti.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: pulsanti[i]),
            ],
          ]),
        ],
        // Nota 617 V3: staff, incompleta: un pulsante chiaro per completarla (card dei fornitori,
        // Calcola se non ci sono, poi Salva o Genera), oltre alla riga del servizio
        // Nota 632: anche la richiesta dal sito (prima la conferma, poi i fornitori)
        if (s['staff'] is Map && !widget.vecchia && s['generata'] == false) ...[
          const SizedBox(height: 20),
          PulsanteInRilievo(
            altezza: 48,
            onPressed: () => _apriFornitori(s),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.local_shipping_outlined, size: 20),
              const SizedBox(width: 12),
              Flexible(child: Text(TestiAdmin.t('completa_spedizione'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            ]),
          ),
        ],
        // Nota 510 V10: staff, spedizione non generata: richiesta di pagamento al cliente.
        // Nota 510 V14: per l'occasionale (senza codice cliente) la richiesta del gestionale, anche dopo
        if (s['staff'] is Map && !widget.richiesta)
          RichiestaPagamentoStaff(spedizioneId: widget.id, spedizione: s),
        // gli altri documenti (proforma, reso, allegati) come prima
        if (!widget.vecchia && (altri.isNotEmpty || etichetta == null)) ...[
          const SizedBox(height: 16),
          _titolo(t.t('documenti_spedizione')),
          if (altri.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(t.t('nessun_documento'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
            ),
          for (final d in altri)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Stile.verdeTesto,
                  side: BorderSide(color: Stile.bordoVerde),
                  shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                  minimumSize: const Size.fromHeight(44),
                  alignment: Alignment.centerLeft,
                ),
                icon: _scaricando == d['url']
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.picture_as_pdf_outlined, color: Stile.rossoLeggero),
                label: Text(_nomeDocumento(d), overflow: TextOverflow.ellipsis),
                onPressed: () => _apriDocumento(d),
              ),
            ),
        ],
        // 4. tracciamento in fondo
        const SizedBox(height: 20),
        SpedizioniCard(
          fascia: null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(t.t('tracciamento'),
                  style: TextStyle(color: spedizioniTenue(context), fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 6),
              if (_passaggi.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(t.t('nessun_passaggio'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
                ),
              for (var i = 0; i < _passaggi.length; i++) _passaggio(_passaggi[i], i == 0, coloreStato),
              // Nota 527: stesso «Condividi» del tracciamento pubblico (cliente e staff), con la
              // lettera di vettura: il link apre la pagina pubblica del sito
              if (!widget.richiesta && '${s['awb'] ?? ''}'.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                PulsanteCondividiTracciamento(
                  numero: '${s['awb']}'.replaceAll(' ', '').trim(),
                  stato: _passaggi.isEmpty ? null : _passaggi.first['testo'],
                  vettore: '${s['vettore'] ?? ''}',
                ),
                const SizedBox(height: 6),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  /// Icona e scritta dentro i pulsanti, che si stringono se lo spazio non basta
  Widget _etichettaPulsante(Widget icona, String testo) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          icona,
          const SizedBox(width: 8),
          Text(testo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        ]),
      );

  /// «Etichetta»: senza bordo, fondo grigio come la fascia delle card
  Widget _pulsanteEtichetta(Testi t, Map<String, String> etichetta) {
    final colore = context.colori.testo;
    return SizedBox(
      height: 44,
      child: Material(
        color: context.colori.fascia,
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _scaricando == null ? () => _apriDocumento(etichetta) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: DefaultTextStyle.merge(
                style: TextStyle(color: colore),
                child: _etichettaPulsante(
                    _scaricando == etichetta['url']
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: colore))
                        : Icon(Icons.print_outlined, size: 20, color: colore),
                    t.t('doc_etichetta_breve')),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _righeRitiro(Testi t, Map<String, dynamic> r) {
    String v(String k) => '${r[k] ?? ''}'.trim();
    String ora(String k) => v(k).length >= 5 ? v(k).substring(0, 5) : v(k);
    String fascia(String a, String b) => [ora(a), ora(b)].where((x) => x.isNotEmpty).join(' – ');
    final data = v('data_ritiro');
    return [
      _riga(t.t('stato'), v('stato')),
      _riga(t.t('corriere_ritiro'), v('vettore')),
      _riga(t.t('giorno_ritiro'), data.length >= 10 ? Api.dataBreve(data) : data),
      _riga(t.t('mattino_dalle'), fascia('ora_mattino_dalle', 'ora_mattino_alle')),
      _riga(t.t('pomeriggio_dalle'), fascia('ora_pomeriggio_dalle', 'ora_pomeriggio_alle')),
      _riga(t.t('pronti_dalle'), ora('ora_pronti_dalle')),
      _riga(t.t('punto_ritiro'), v('punto_ritiro')),
      _riga(t.t('prenotazione_ritiro'), v('booking_id')),
      _riga(t.t('note_ritiro'), v('note')),
    ];
  }

  /// «2 kg · 30×20×10 cm» (nota 434 V50 V35)
  static String _misureCollo(Map c, String lingua, {bool conPeso = true}) {
    num? n(dynamic v) => v is num ? v : num.tryParse('$v');
    final peso = n(c['peso']);
    final misure = [n(c['lunghezza']), n(c['larghezza']), n(c['altezza'])];
    return [
      if (conPeso && peso != null && peso > 0) '${_numero(peso, lingua)} kg',
      if (misure.every((m) => m != null && m > 0)) '${misure.map((m) => _numero(m!, lingua)).join('×')} cm',
    ].join(' · ');
  }

  /// Nota 434 V50 V35: senza zeri in fondo (3,5 kg, non 3,50 kg)
  static String _numero(num v, String lingua) {
    final testo = v == v.roundToDouble()
        ? v.toStringAsFixed(0)
        : v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
    return lingua == 'en' ? testo : testo.replaceAll('.', ',');
  }

  /// Nota 510 V9: le card dei fornitori del box del servizio, solo per lo staff.
  /// Nota 510 V26: si aprono dalla riga «Servizio» (la riga «Fornitori» non c'e' piu')
  Widget _rigaServizio(Map<String, dynamic> s, Widget riga) {
    if (s['staff'] is! Map) return riga;
    return InkWell(onTap: () => _apriFornitori(s), child: riga);
  }

  /// Le card dei fornitori dello staff: Calcola, scelta, Salva o Genera (nota 617 V3).
  /// Nota 623: dopo una correzione di CAP, citta' o colli le card si ricalcolano da sole; un errore
  /// della generazione su un dato (es. «Provincia destinatario») porta alla sezione da correggere
  Future<void> _apriFornitori(Map<String, dynamic> s) async {
    // Nota 632: la richiesta dal sito prima si conferma (nasce la spedizione da completare)
    if (widget.richiesta) {
      await _confermaRichiesta();
      return;
    }
    final calcola = _ricalcolaServizi;
    _ricalcolaServizi = false;
    String? campo;
    String? messaggio;
    final cambiata = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataFornitori(
            spedizioneId: widget.id,
            generata: s['generata'] == true,
            servizio: '${s['servizio'] ?? ''}',
            calcolaSubito: calcola,
            correggi: s['generata'] == true
                ? null
                : (c, m) {
                    campo = c;
                    messaggio = m;
                  },
            fiscali: (((s['staff'] as Map?)?['fiscali'] as Map?) ?? {}).cast<String, dynamic>())));
    if (!mounted) return;
    if (campo != null) {
      await _modifica(campo!.startsWith('mitt') ? 'mitt' : campo!.startsWith('dest') ? 'dest' : 'colli',
          campo: campo, messaggio: messaggio);
      return;
    }
    if (cambiata == true) _carica();
  }

  /// Nota 623: correzioni fatte con CAP, citta' o colli diversi: le card vanno ricalcolate
  bool _ricalcolaServizi = false;

  /// Nota 632: «Completa la spedizione» di una richiesta dal sito: la conferma (la stessa del
  /// gestionale), poi la scheda della spedizione nata, che apre subito le card dei fornitori
  Future<void> _confermaRichiesta() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(TestiAdmin.t('conferma_richiesta_domanda'), textAlign: TextAlign.center),
        actions: [
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(TestiAdmin.t('annulla')))),
            const SizedBox(width: 12),
            Expanded(
                child: ElevatedButton(
                    onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('conferma_richiesta_si')))),
          ]),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _attesa = true);
    try {
      final nuova = await Api.confermaRichiestaStaff(widget.id);
      if (!mounted) return;
      if (nuova == null) {
        setState(() => _attesa = false);
        _avviso(TestiAdmin.t('errore_caricamento'));
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(TestiAdmin.t('richiesta_confermata').replaceAll('{n}', _mosGruppi(nuova)))));
      // l'elenco «Incomplete» si rilegge (true) e al posto della richiesta c'e' la spedizione
      await Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => SchermataDettaglioSpedizione(id: nuova, apriFornitori: true)),
          result: true);
    } on ErroreApi catch (e) {
      if (!mounted) return;
      setState(() => _attesa = false);
      _avviso(e.messaggio ?? TestiAdmin.t('errore_caricamento'));
    }
  }

  /// Nota 623: staff, incompleta: Mittente, Destinatario e Colli si toccano e si correggono.
  /// Nota 632: anche la richiesta dal sito ancora da confermare
  bool _puoModificare(Map<String, dynamic> s) => s['staff'] is Map && !widget.vecchia && s['generata'] == false;

  Widget _modificabile(Map<String, dynamic> s, String sezione, Widget figlio) {
    if (!_puoModificare(s)) return figlio;
    return InkWell(
      borderRadius: Stile.angoli,
      onTap: () => _modifica(sezione),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        figlio,
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            const Icon(Icons.edit, size: 14, color: Stile.verde),
            const SizedBox(width: 4),
            Text(TestiAdmin.t('modifica_sezione'), style: TextStyle(color: Stile.verdeTesto, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  Future<void> _modifica(String sezione, {String? campo, String? messaggio}) async {
    final esito = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(
        builder: (_) => SchermataModificaIncompleta(
            spedizioneId: widget.id, sezione: sezione, campo: campo, messaggio: messaggio, richiesta: widget.richiesta)));
    if (esito == null || !mounted) return;
    if (esito['ricalcola'] == true) _ricalcolaServizi = true;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(TestiAdmin.t(esito['ricalcola'] == true ? 'dati_salvati_ricalcola' : 'dati_salvati'))));
    _carica();
  }

  Widget _titolo(String testo) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600)),
      );

  Widget _valore(String testo) => Text(testo,
      textAlign: TextAlign.right,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.colori.testo));

  /// Nota 434 V50 V35: etichetta grigia a sinistra, valore a destra
  Widget _voce(String etichetta, Widget valore) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(etichetta, style: TextStyle(color: spedizioniTenue(context), fontSize: 13)),
          ),
          const SizedBox(width: 16),
          Expanded(child: Align(alignment: Alignment.centerRight, child: valore)),
        ]),
      );

  Widget _riga(String etichetta, String valore) {
    if (valore.trim().isEmpty) return const SizedBox.shrink();
    return _voce(etichetta, _valore(valore));
  }

  /// Nota 434 V50 V35: Da / A completi: nome in grassetto, via, CAP citta' · nazione, telefono
  Widget _persona(String etichetta, dynamic dati) {
    if (dati is! Map) return const SizedBox.shrink();
    String nome(dynamic v) => Api.nomeProprio(v == null ? '' : '$v'.trim());
    final societa = nome(dati['societa']);
    return SpedizioniLato(
      etichetta: etichetta,
      nome: societa.isNotEmpty ? societa : nome(dati['contatto']),
      righe: [
        nome(dati['indirizzo']),
        [nome(dati['citta']), nome(dati['nazione'])].where((v) => v.isNotEmpty).join(' · '),
        '${dati['telefono'] ?? ''}'.trim(),
      ],
      azione: _googleIndirizzo([dati['societa'], dati['indirizzo'], dati['citta'], dati['nazione']]),
    );
  }

  /// 24.11.26: la mappa apre la scheda del luogo su Google Maps, come nel gestionale
  Widget? _googleIndirizzo(List<dynamic> parti) {
    final cerca = parti.map((v) => '${v ?? ''}'.trim()).where((v) => v.isNotEmpty).join(', ');
    if (cerca.isEmpty) return null;
    return Tooltip(
      message: Testi.di(context).t('apri_mappa'),
      child: InkWell(
        borderRadius: Stile.angoli,
        onTap: () async {
          final url = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': cerca});
          try {
            await launchUrl(url, mode: LaunchMode.externalApplication);
          } catch (_) {}
        },
        // Nota 434 V6: icona della mappa (la «G» di Google come pulsante non va bene per il marchio)
        child: Icon(Icons.place, size: 16, color: Stile.verdeTesto),
      ),
    );
  }

  /// Punto scelto. Nota 510 V27: come «Da» e «A» (etichetta, nome, indirizzo, luogo e orari
  /// su righe loro, a sinistra); per lo staff, finche' la spedizione non e' generata, la X per
  /// toglierlo (la stessa funzione della X del form del gestionale)
  Widget? _punto(String etichetta, dynamic p, String ruolo, Map<String, dynamic> s) {
    if (p is! Map) return null;
    final nome = '${p['nome'] ?? ''}'.trim();
    final tipo = '${p['tipo'] ?? ''}'.trim();
    final titolo = tipo.isNotEmpty && nome.isNotEmpty && !nome.toLowerCase().startsWith(tipo.toLowerCase())
        ? '$tipo · $nome'
        : (nome.isNotEmpty ? nome : tipo);
    final righe = ['${p['indirizzo'] ?? ''}'.trim(), '${p['luogo'] ?? ''}'.trim(), '${p['orari'] ?? ''}'.trim()];
    if (titolo.isEmpty && righe.every((r) => r.isEmpty)) return null;
    final togli = Api.staff && !widget.richiesta && !widget.vecchia && s['generata'] == false;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: SpedizioniLato(
          etichetta: etichetta,
          nome: titolo,
          righe: righe,
          azione: _googleIndirizzo([p['nome'], p['indirizzo'], p['luogo']]),
        ),
      ),
      if (togli)
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: TestiAdmin.t('togli_punto'),
            child: Material(
              color: Stile.rosso.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(
                  borderRadius: Stile.angoli, side: BorderSide(color: Stile.rosso.withValues(alpha: 0.5))),
              child: InkWell(
                borderRadius: Stile.angoli,
                onTap: () => _togliPunto(ruolo),
                child: const SizedBox(width: 40, height: 40, child: Icon(Icons.close, color: Stile.rosso, size: 24)),
              ),
            ),
          ),
        ),
    ]);
  }

  /// Nota 510 V27: toglie il punto salvato (POST /api/delivery-point/remove del gestionale)
  Future<void> _togliPunto(String ruolo) async {
    final si = await chiediTogliPunto(context);
    if (si != true || !mounted) return;
    try {
      await Api.togliPunto(widget.id, ruolo);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(TestiAdmin.t('punto_tolto'), textAlign: TextAlign.center)));
      await _carica();
    } on ErroreApi catch (e) {
      if (mounted) _avviso(e.messaggio ?? TestiAdmin.t('errore_caricamento'));
    }
  }

  /// Nota 434 V50 V35: stato in grassetto leggero, sotto «data · ora · luogo» in grigio;
  /// il pallino dell'ultimo passaggio nel colore dello stato
  Widget _passaggio(Map<String, String> p, bool ultimo, Color coloreStato) {
    final tenue = spedizioniTenue(context);
    final sotto = [p['data'], p['ora'], p['luogo']].where((v) => v != null && v.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 12),
            child: Icon(Icons.circle, size: 11, color: ultimo ? coloreStato : tenue),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p['testo'] ?? '',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.colori.testo)),
                if (sotto.isNotEmpty) Text(sotto, style: TextStyle(color: tenue, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
