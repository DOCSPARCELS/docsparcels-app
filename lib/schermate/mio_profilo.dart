import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widget/zoom_immagine.dart';
import '../config.dart';
import '../servizi/assistenza_remota.dart';
import '../servizi/api.dart';
import '../servizi/apple.dart';
import '../servizi/chiave.dart';
import '../servizi/google.dart';
import '../servizi/lingua.dart';
import '../stile.dart';
import '../widget/codice_contatto.dart';
import '../widget/barra.dart';
import '../testi.dart';
import '../widget/accordo_cap_citta.dart';
import '../widget/campo_cap.dart';
import '../widget/indirizzo_google.dart';
import '../widget/scelta_nazione.dart';
import 'entrata.dart';
import 'nuova_spedizione.dart';
import 'profilo.dart';
import '../widget/scelta_tema.dart';
import '../widget/scelta_lingua.dart';
import '../widget/preferenze_notifiche.dart';
import '../widget/pulsanti.dart';
import '../servizi/biometria.dart';
import '../admin/barra_staff.dart';
import '../admin/home_staff.dart';
import '../admin/testi_admin.dart';
import '../widget/avviso_cap.dart';

/// Il mio profilo (nota 372): account, la mia scheda, rubrica, lingua. Come «Il mio profilo» e
/// «La mia scheda» del sito; i dati fiscali nell'app sono solo da vedere.
class SchermataMioProfilo extends StatefulWidget {
  const SchermataMioProfilo({super.key});

  @override
  State<SchermataMioProfilo> createState() => _SchermataMioProfiloState();
}

String _testo(dynamic v) => v == null ? '' : '$v'.trim();

Future<void> _esitoErrore(BuildContext context, ErroreApi e) async {
  if (e.codice == 'chiave_non_valida') {
    await Api.esci();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
    return;
  }
  if (!context.mounted) return;
  _avviso(context, e.messaggio ?? Testi.di(context).errore(e.codice));
}

void _avviso(BuildContext context, String testo) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo, textAlign: TextAlign.center)));

class _SchermataMioProfiloState extends State<SchermataMioProfilo> {
  Map<String, dynamic>? _account;
  Map<String, dynamic>? _scheda;
  Map<String, String> _intestazioni = {};
  bool _attesa = true;
  bool _cambiato = false;
  String? _errore;

  /// Nota 532: il visualizzatore vede il profilo ma non cambia niente (resta solo «Esci»);
  /// il server rifiuta comunque
  bool _solaLettura = false;

  @override
  void initState() {
    super.initState();
    ArchivioChiave.ruolo().then((r) {
      if (mounted && r == 'visualizzatore') setState(() => _solaLettura = true);
    });
    _carica();
  }

  /// Nota 532: sezione spenta per il visualizzatore (grigia, non risponde ai tocchi)
  Widget _spento(Widget figlio) =>
      _solaLettura ? IgnorePointer(child: Opacity(opacity: 0.45, child: figlio)) : figlio;

  Future<void> _carica() async {
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      // Nota 532: il visualizzatore non ha una scheda cliente (codice dimostrativo): senza
      // scheda il profilo si apre lo stesso, con la sezione «La mia scheda» vuota
      Future<Map<String, dynamic>> scheda() async {
        try {
          return await Api.miaScheda();
        } on ErroreApi catch (e) {
          if (_solaLettura || e.stato == 404) return <String, dynamic>{};
          rethrow;
        }
      }

      final r = await Future.wait([Api.mioAccount(), scheda(), Api.intestazioniImmagine()]);
      if (!mounted) return;
      setState(() {
        _account = r[0];
        _scheda = r[1];
        _intestazioni = r[2].cast<String, String>();
      });
    } on ErroreApi catch (e) {
      if (!mounted) return;
      await _esitoErrore(context, e);
      if (mounted) setState(() => _errore = e.messaggio ?? Testi.di(context).errore(e.codice));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  // ------------------------------------------------------------------ account

  Future<void> _modificaAccount() async {
    final t = Testi.di(context);
    final a = _account ?? {};
    final nome = TextEditingController(text: _testo(a['nome']));
    final cognome = TextEditingController(text: _testo(a['cognome']));
    final email = TextEditingController(text: _testo(a['email']));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(t.t('il_mio_account'), textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nome, decoration: InputDecoration(labelText: t.t('nome'))),
            const SizedBox(height: 12),
            TextField(controller: cognome, decoration: InputDecoration(labelText: t.t('cognome'))),
            const SizedBox(height: 12),
            TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: t.t('email_campo'))),
          ]),
        ),
        actions: [_dueBottoni(c, t.t('annulla'), t.t('salva'))],
      ),
    );
    final valori = [nome.text.trim(), cognome.text.trim(), email.text.trim().toLowerCase()];
    Future.delayed(const Duration(seconds: 1), () {
      nome.dispose();
      cognome.dispose();
      email.dispose();
    });
    if (ok != true || !mounted) return;
    try {
      await Api.salvaAccount(valori[0], valori[1], valori[2]);
      _cambiato = true;
      if (mounted) _avviso(context, t.t('salvato'));
      await _carica();
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  Future<void> _cambiaPassword() async {
    final t = Testi.di(context);
    final campi = [TextEditingController(), TextEditingController(), TextEditingController()];
    final etichette = [t.t('password_attuale'), t.t('password_nuova'), t.t('password_conferma')];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(t.t('cambia_password'), textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++) ...[
              TextField(controller: campi[i], obscureText: true, decoration: InputDecoration(labelText: etichette[i])),
              if (i < 2) const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            Text(t.t('password_regola'), style: TextStyle(color: Stile.grigio, fontSize: 12)),
          ]),
        ),
        actions: [_dueBottoni(c, t.t('annulla'), t.t('salva'))],
      ),
    );
    final valori = campi.map((c) => c.text).toList();
    Future.delayed(const Duration(seconds: 1), () {
      for (final c in campi) {
        c.dispose();
      }
    });
    if (ok != true || !mounted) return;
    try {
      await Api.cambiaPassword(valori[0], valori[1], valori[2]);
      if (mounted) _avviso(context, t.t('password_cambiata'));
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  Future<void> _foto() async {
    final t = Testi.di(context);
    final haFoto = _account?['foto'] != null;
    final scelta = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: Stile.verde),
              title: Text(t.t('scegli_foto')),
              onTap: () => Navigator.pop(c, 'galleria')),
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: Stile.verde),
              title: Text(t.t('scatta_foto')),
              onTap: () => Navigator.pop(c, 'fotocamera')),
          if (haFoto)
            ListTile(
                leading: const Icon(Icons.delete_outline, color: Stile.rosso),
                title: Text(t.t('togli_foto')),
                onTap: () => Navigator.pop(c, 'togli')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (scelta == null || !mounted) return;
    try {
      if (scelta == 'togli') {
        await Api.togliFoto();
      } else {
        final file = await ImagePicker().pickImage(
            source: scelta == 'galleria' ? ImageSource.gallery : ImageSource.camera,
            maxWidth: 1024,
            maxHeight: 1024,
            imageQuality: 88);
        if (file == null) return;
        await Api.caricaFoto(await file.readAsBytes(), file.name);
      }
      _cambiato = true;
      await _carica();
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    } catch (_) {
      if (mounted) _avviso(context, t.t('foto_non_caricata'));
    }
  }

  Future<void> _eliminaAccount() async {
    // Nota 373 V43: chi e' entrato con Apple o Google conferma con loro, senza password
    String? accessoCon;
    try {
      accessoCon = await ArchivioChiave.accessoCon();
    } catch (_) {}
    if (!mounted) return;
    if (accessoCon == 'apple' || accessoCon == 'google') return _eliminaAccountConferma(accessoCon!);
    final t = Testi.di(context);
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(t.t('elimina_account'), textAlign: TextAlign.center),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.t('elimina_account_testo'), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextField(controller: password, obscureText: true, decoration: InputDecoration(labelText: t.t('password'))),
        ]),
        actions: [_dueBottoni(c, t.t('annulla'), t.t('elimina'), rosso: true)],
      ),
    );
    final valore = password.text;
    Future.delayed(const Duration(seconds: 1), password.dispose);
    if (ok != true || !mounted) return;
    // Nota 434 V7: seconda conferma, scrivendo la parola
    if (!await _confermaParola(t) || !mounted) return;
    try {
      await Api.eliminaAccount(valore);
      await Api.esci();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  /// Nota 434 V7: seconda conferma dell'eliminazione: si scrive la parola «elimina»
  /// (nella lingua dell'app), maiuscole e minuscole indifferenti.
  Future<bool> _confermaParola(Testi t) async {
    final parola = t.t('parola_elimina');
    final campo = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, aggiorna) => AlertDialog(
          shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
          title: Text(t.t('elimina_account'), textAlign: TextAlign.center),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t.t('elimina_scrivi_parola').replaceAll('{parola}', parola), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextField(
              controller: campo,
              autocorrect: false,
              autofocus: true,
              onChanged: (_) => aggiorna(() {}),
              decoration: InputDecoration(hintText: parola),
            ),
          ]),
          actions: [
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(t.t('annulla')))),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Stile.rosso),
                  onPressed: campo.text.trim().toLowerCase() == parola.toLowerCase() ? () => Navigator.pop(c, true) : null,
                  child: Text(t.t('elimina')),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
    Future.delayed(const Duration(seconds: 1), campo.dispose);
    return ok == true;
  }

  /// Eliminazione confermata con Apple o Google (nota 373 V43). Per Apple il gestionale
  /// revoca anche l'accesso presso Apple.
  Future<void> _eliminaAccountConferma(String fornitore) async {
    final t = Testi.di(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(t.t('elimina_account'), textAlign: TextAlign.center),
        content: Text(t.t(fornitore == 'apple' ? 'elimina_account_testo_apple' : 'elimina_account_testo_google'),
            textAlign: TextAlign.center),
        actions: [_dueBottoni(c, t.t('annulla'), t.t('elimina'), rosso: true)],
      ),
    );
    if (ok != true || !mounted) return;
    // Nota 434 V7: seconda conferma, scrivendo la parola
    if (!await _confermaParola(t) || !mounted) return;
    try {
      Map<String, dynamic>? credenziali;
      if (fornitore == 'apple') {
        final c = await AccessoApple.credenziali();
        if (c != null) credenziali = {'id_token': c.gettone, 'codice': c.codice};
      } else {
        final gettone = await AccessoGoogle.gettone();
        if (gettone != null) credenziali = {'id_token': gettone};
      }
      if (credenziali == null || !mounted) return;
      await Api.eliminaAccountConferma(fornitore, credenziali);
      await Api.esci();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    } catch (_) {
      if (mounted) _avviso(context, t.errore('generico'));
    }
  }

  // ------------------------------------------------------------------ lingua

  /// Esci da questo telefono (prima era nella pagina principale)
  Future<void> _richiediAssistenza() async {
    try {
      await AssistenzaRemota.richiedi();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Testi.di(context).t('assistenza_non_riuscita'))));
    }
  }

  Future<void> _esci() async {
    final t = Testi.di(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(t.t('conferma_uscita'), textAlign: TextAlign.center),
        actions: [_dueBottoni(c, t.t('no'), t.t('si'))],
      ),
    );
    if (si != true || !mounted) return;
    await Api.esci();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
  }

  Future<void> _lingua(String lingua) async {
    await LinguaApp.imposta(lingua);
    try {
      await Api.cambiaLingua(lingua);
    } on ErroreApi catch (_) {
      // l'app cambia lo stesso: le notifiche restano nella lingua di prima
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) Navigator.of(context).pop(_cambiato);
      },
      child: Scaffold(
        appBar: barraApp(context, titolo: t.t('il_mio_profilo')),
        body: SafeArea(
          child: _attesa && _account == null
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
      ),
    );
  }

  Widget _contenuto(Testi t) {
    final a = _account ?? {};
    final s = _scheda ?? {};
    final mod = (s['modificabili'] as Map?)?.cast<String, dynamic>() ?? {};
    final fisc = (s['solo_lettura'] as Map?)?.cast<String, dynamic>() ?? {};
    final cond = (s['condizioni'] as Map?)?.cast<String, dynamic>() ?? {};
    final foto = a['foto'] as String?;
    final iniziali = [a['nome'], a['cognome']]
        .map((v) => _testo(v))
        .where((v) => v.isNotEmpty)
        .map((v) => v[0].toUpperCase())
        .join();
    // Nota 434 V21 (proposta V10): sezioni raccolte, si aprono con un tocco
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (_solaLettura)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CardApp(
            child: Row(children: [
              const Icon(Icons.lock_outline, color: Stile.matita, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(t.t('profilo_sola_lettura'), style: const TextStyle(fontSize: 14))),
            ]),
          ),
        ),
      CardApp(
        child: Row(children: [
        // Nota 434 V50 V35: resta la foto vera; senza foto le iniziali su un cerchio grigio chiaro
        // Nota 567 V5: con la foto il tocco la apre grande (zoom); la matita la cambia.
        // Senza foto il tocco fa quello di prima: sceglie la foto.
        GestureDetector(
          onTap: foto != null
              ? () => apriZoomImmagine(context, NetworkImage('${Config.indirizzo}$foto', headers: _intestazioni))
              : (_solaLettura ? null : _foto),
          child: Stack(children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: context.temaScuro ? const Color(0xFF5D6170) : const Color(0xFFEEEFF2),
              foregroundImage: foto == null ? null : NetworkImage('${Config.indirizzo}$foto', headers: _intestazioni),
              child: Text(iniziali.isEmpty ? '?' : iniziali,
                  style: TextStyle(
                      color: context.temaScuro ? const Color(0xFFC8CAD0) : const Color(0xFF7A7F88),
                      fontSize: 20,
                      fontWeight: FontWeight.w600)),
            ),
            if (!_solaLettura)
            Positioned(
              right: -1,
              bottom: -1,
              child: GestureDetector(
                onTap: _foto,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: context.temaScuro ? Stile.verde : Stile.verdePulsanti,
                  child: const Icon(Icons.edit, size: 12, color: Colors.white)),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${_testo(a['nome'])} ${_testo(a['cognome'])}'.trim(),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text(_testo(a['email']), style: TextStyle(color: Stile.grigio, fontSize: 13)),
          ]),
        ),
        IconButton(
            tooltip: t.t('modifica'),
            icon: Icon(Icons.edit, color: _solaLettura ? Stile.grigio : Stile.matita),
            onPressed: _solaLettura ? null : _modificaAccount),
      ]),
      ),
      // Nota 434 V50 V35: «Account» al posto di «Il mio account»
      _Titolo(t.t('account_sezione')),
      _SezioneRaccolta(icona: Icons.lock_outline, titolo: t.t('dati_password'), figli: [
      _Riga(t.t('nome_utente'), _testo(a['nome_utente']), stretta: true),
      _Riga(t.t('codice_cliente'), _testo(a['codice']), stretta: true),
      _Riga(t.t('registrato_il'), _testo(a['registrato_il']).split(' - ').first, stretta: true),
      _Riga(t.t('ultimo_accesso'), _testo(a['ultimo_accesso']).replaceAll(' - ', ' · '), stretta: true),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(42), textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w600)),
        icon: const Icon(Icons.lock_outline, size: 18),
        label: Text(t.t('cambia_password')),
        onPressed: _solaLettura ? null : _cambiaPassword,
      ),
      ]),
      // Face ID / impronta: accensione e spegnimento (prima stava sotto il tema)
      _spento(const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: CardApp(padding: EdgeInsets.fromLTRB(12, 2, 8, 2), child: _InterruttoreBiometria()),
      )),
      _SezioneRaccolta(icona: Icons.badge_outlined, titolo: t.t('la_mia_scheda'), figli: [
      // --------------------------------------------------------- la mia scheda
      Row(children: [
        const Spacer(),
        IconButton(
          tooltip: t.t('modifica'),
          // Nota 434 V50 V35: matita arancione, subito sotto la freccia
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 32),
          icon: Icon(Icons.edit, color: s['id'] == null || _solaLettura ? Stile.grigio : Stile.matita),
          onPressed: s['id'] == null || _solaLettura
              ? null
              : () async {
                  final salvato = await Navigator.of(context).push<bool>(MaterialPageRoute(
                      builder: (_) => SchermataContatto(id: s['id'] as int, iniziale: mod, propria: true)));
                  if (salvato == true) _carica();
                },
        ),
      ]),
      _Sottotitolo(t.t('indirizzo_operativo'), primo: true),
      // Nota 373 V23: righe raccolte come la sede legale; sotto, staccati, i recapiti
      _Riga(t.t('indirizzo'), _blocco(mod, 'op'), stretta: true, grassettoPrimaRiga: true),
      const SizedBox(height: 4),
      _Riga(t.t('referente'), _testo(mod['resp_settore_op']), stretta: true),
      _Riga(t.t('telefono'), _testo(mod['telefono_op']), stretta: true),
      _Riga(t.t('email_campo'), _testo(mod['email_op']), stretta: true),
      _Sottotitolo(t.t('ritiro_abituale')),
      _Riga(t.t('mattino'), _fascia(mod['ritiro_ora_mattino_dalle'], mod['ritiro_ora_mattino_alle']), stretta: true),
      _Riga(t.t('pomeriggio'), _fascia(mod['ritiro_ora_pomeriggio_dalle'], mod['ritiro_ora_pomeriggio_alle']),
          stretta: true),
      _Riga(t.t('pronti_dalle'), _testo(mod['ritiro_ora_pronti_dalle']), stretta: true),
      _Riga(t.t('punto_ritiro'), _testo(mod['ritiro_punto']), stretta: true),
      _Riga(t.t('note_ritiro'), _testo(mod['ritiro_istruzioni_note']), stretta: true),
      // Nota 434 V50 V35: tolta la frase sotto «Dati fiscali»
      _Sottotitolo(t.t('dati_fiscali')),
      _Riga(t.t('sede_legale'), _blocco(fisc, 'leg'), stretta: true, grassettoPrimaRiga: true),
      const SizedBox(height: 4),
      _Riga(t.t('partita_iva'), _testo(fisc['partita_iva']), stretta: true),
      _Riga(t.t('codice_fiscale'), _testo(fisc['codice_fiscale']), stretta: true),
      // Nota 460: il codice IVA come nella scheda admin («descrizione - codice»), mandato dal server dalla nota 437
      _Riga(t.t('codice_iva'), _testo(fisc['codice_iva']), stretta: true),
      _Riga('PEC', _testo(fisc['pec']).toLowerCase(), stretta: true),
      _Riga('SDI', _testo(fisc['codice_univoco']), stretta: true),
      // Nota 373 V24: come nella scheda admin, 1 = attivo, tutto il resto non attivo
      // Nota 434 V50 V35: «EORI IT» ed «EORI GB» al posto dell'unico «EORI»
      // Nota 510 V30: come nel form del gestionale, «Attivo» se attivo, altrimenti vuoto (niente «Non attivo»)
      _Riga('EORI IT', _testo(fisc['codice_eori']) == '1' ? t.t('eori_attivo') : '',
          colore: Stile.verdeTesto, stretta: true),
      // EORI GB del contatto (contatti.eori_gb, GB + 12 cifre): diventa uno stato come l'EORI IT
      _Riga('EORI GB', _eoriGbAttivo(fisc['eori_gb']) ? t.t('eori_attivo') : '',
          colore: Stile.verdeTesto, stretta: true),
      _Sottotitolo(t.t('condizioni')),
      _Riga(t.t('termini_pagamento'), _testo(cond['termini']), stretta: true),
      _Riga(t.t('assicurazione'), _percentuale(cond['assicurazione'], t), stretta: true),
      _Riga(t.t('contrassegno'), _percentuale(cond['contrassegno'], t), stretta: true),
      // Nota 460 V3: a zero (o se manca) il trattino «–», sopra zero l'importo
      _Riga(t.t('supplemento_residenziale'),
          cond['residenziale'] is num && (cond['residenziale'] as num) > 0 ? SchermataProfiloState.euro(cond['residenziale'] as num, t.lingua) : '',
          stretta: true),
      _Riga(t.t('supplemento_carburante'), cond['carburante'] is num ? '${_numero(cond['carburante'] as num, t)}%' : '',
          stretta: true),
      const SizedBox(height: 4),
      ]),
      _VoceProfilo(
        icona: Icons.people,
        titolo: t.t('rubrica'),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => SchermataRubrica(codiceCliente: _testo(a['codice'])))),
      ),
      _Titolo(t.t('notifiche')),
      _SezioneRaccolta(icona: Icons.notifications_none, titolo: t.t('scegli_notifiche'), figli: [
        _spento(const PreferenzeNotifiche()),
        _spento(const TabellaNotifiche()), // nota 567 V3
      ]),
      _Titolo(t.t('aspetto_lingua')),
      _SezioneRaccolta(
          icona: Icons.contrast, titolo: t.t('tema'), figli: [_spento(const SceltaTema(iconeColorate: true))]),
      _SezioneRaccolta(icona: Icons.translate, titolo: t.t('lingua'), figli: [
        // Nota 373 V11: uguali all'accesso
        _spento(SceltaLingua(scegli: _lingua)),
      ]),
      // Nota 538 V2: assistenza remota come sul sito (non per il visualizzatore dimostrativo ne' per lo staff)
      if (!_solaLettura && !Api.staff) ...[
        _Titolo(t.t('assistenza_remota')),
        _VoceProfilo(icona: Icons.support_agent, titolo: t.t('assistenza_richiedi'), onTap: _richiediAssistenza),
      ],
      const SizedBox(height: 12),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(44), textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 16, fontWeight: FontWeight.w600)),
        icon: const Icon(Icons.logout, size: 20),
        label: Text(t.t('esci')),
        onPressed: _esci,
      ),
      const SizedBox(height: 12),
      // Nota 373 V9: rosso pieno con il testo bianco; nota 434 V50 V35: in rilievo
      PulsanteInRilievo(
        colore: Stile.cestino,
        altezza: 44,
        // Nota 510 V28: solo l'utente dei revisori di Apple puo' eliminare l'account da visualizzatore
        onPressed: _solaLettura && _testo(a['nome_utente']) != 'revisori.app' ? null : _eliminaAccount,
        child: Text(t.t('elimina_account'), style: const TextStyle(fontSize: 16)),
      ),
      const SizedBox(height: 8),
      // Nota 434 V21: link a privacy e condizioni del sito
      Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
        TextButton(
          // Nota 434 V50 V36 V2: margini stretti e testo 13, i due link stanno su una riga anche sui telefoni stretti
          style: TextButton.styleFrom(
              foregroundColor: Stile.verdeTesto,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w500)),
          onPressed: () => _apriSito('https://www.docsparcels.com/privacy-policy'),
          child: Text(t.t('privacy')),
        ),
        Text('·', style: TextStyle(color: Stile.grigio)),
        TextButton(
          // Nota 434 V50 V36 V2: margini stretti e testo 13, i due link stanno su una riga anche sui telefoni stretti
          style: TextButton.styleFrom(
              foregroundColor: Stile.verdeTesto,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: const TextStyle(fontFamily: 'Montserrat', fontSize: 13, fontWeight: FontWeight.w500)),
          onPressed: () => _apriSito('https://www.docsparcels.com/termini-condizioni-generali-di-trasporto'),
          child: Text(t.t('condizioni_trasporto'), textAlign: TextAlign.center),
        ),
      ]),
    ]);
  }

  /// Societa', indirizzo, «CAP città provincia nazione»: [lato] 'op' (operativo) o 'leg' (sede legale)
  /// Nota 434 V50 V35: ultima riga coi puntini, «00185 Roma · RM · Italia»
  static String _blocco(Map<String, dynamic> d, String lato) => [
        Api.nomeProprio(_testo(d['societa_$lato'])),
        [d['indirizzo_$lato'], d['indirizzo2_$lato']].map(_testo).where((v) => v.isNotEmpty).join(', '),
        [
          Api.rigaLuogo(d['cap_$lato'], d['citta_$lato']),
          _testo(d['provincia_$lato']).toUpperCase(),
          Api.nomeProprio(_testo(d['nazione_$lato'])),
        ].where((v) => v.isNotEmpty).join(' · '),
      ].where((v) => v.isNotEmpty).join('\n');

  Future<void> _apriSito(String indirizzo) async {
    try {
      if (await launchUrl(Uri.parse(indirizzo), mode: LaunchMode.inAppBrowserView)) return;
    } catch (_) {}
    try {
      await launchUrl(Uri.parse(indirizzo));
    } catch (_) {}
  }

  static String _fascia(dynamic dalle, dynamic alle) {
    final a = _testo(dalle);
    final b = _testo(alle);
    if (a.isEmpty && b.isEmpty) return '';
    return '$a – $b';
  }

  static String _numero(num v, Testi t) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    return t.lingua == 'en' ? s : s.replaceAll('.', ',');
  }

  static String _percentuale(dynamic dati, Testi t) {
    if (dati is! Map || dati['percentuale'] is! num || (dati['percentuale'] as num) <= 0) return '';
    final minimo = dati['minimo'] is num ? ' · ${t.t('minimo')} ${SchermataProfiloState.euro(dati['minimo'] as num, t.lingua)}' : '';
    return '${_numero(dati['percentuale'] as num, t)}%$minimo';
  }
}

Widget _dueBottoni(BuildContext c, String no, String si, {bool rosso = false}) => Row(children: [
      Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(c, false), child: Text(no))),
      const SizedBox(width: 12),
      Expanded(
        child: ElevatedButton(
          style: rosso ? ElevatedButton.styleFrom(backgroundColor: Stile.rosso) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(si),
        ),
      ),
    ]);

/// Nota 434 V21: sezione del profilo che si apre e si chiude con un tocco
class _SezioneRaccolta extends StatefulWidget {
  const _SezioneRaccolta({required this.icona, required this.titolo, required this.figli});

  final IconData icona;
  final String titolo;
  final List<Widget> figli;

  @override
  State<_SezioneRaccolta> createState() => _SezioneRaccoltaState();
}

class _SezioneRaccoltaState extends State<_SezioneRaccolta> {
  bool _aperta = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: CardApp(
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InkWell(
              onTap: () => setState(() => _aperta = !_aperta),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 13, 10, 13),
                child: Row(children: [
                  Icon(widget.icona, color: Stile.verdeTesto, size: 22),
                  const SizedBox(width: 16),
                  Expanded(child: Text(widget.titolo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                  // Nota 434 V50 V35: freccia verde, in giu' quando la sezione e' aperta
                  Icon(_aperta ? Icons.keyboard_arrow_down : Icons.chevron_right, color: Stile.verdeTesto, size: 22),
                ]),
              ),
            ),
            if (_aperta)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.figli),
              ),
          ]),
        ),
      );
}

/// Nota 434 V21: voce del profilo che apre un'altra schermata
class _VoceProfilo extends StatelessWidget {
  const _VoceProfilo({required this.icona, required this.titolo, required this.onTap});

  final IconData icona;
  final String titolo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: CardApp(
          padding: const EdgeInsets.fromLTRB(12, 13, 10, 13),
          onTap: onTap,
          child: Row(children: [
            Icon(icona, color: Stile.verdeTesto, size: 22),
            const SizedBox(width: 16),
            Expanded(child: Text(titolo, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
            Icon(Icons.chevron_right, color: Stile.verdeTesto, size: 22),
          ]),
        ),
      );
}

class _Titolo extends StatelessWidget {
  const _Titolo(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) => Padding(
        // Nota 434 V50 V35: titoli di sezione verdi, staccati dalla sezione di sopra
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(testo, style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 16)),
      );
}

class _Sottotitolo extends StatelessWidget {
  const _Sottotitolo(this.testo, {this.primo = false});

  final String testo;

  /// Il primo gruppo non ha lo spazio sopra
  final bool primo;

  @override
  Widget build(BuildContext context) => Padding(
        // Nota 434 V50 V35: un po' di spazio fra i gruppi
        padding: EdgeInsets.only(top: primo ? 4 : 18, bottom: 6),
        child: Text(testo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      );
}

/// Nota 510 V30: EORI GB attivo quando il contatto ha il codice (GB + 12 cifre)
bool _eoriGbAttivo(dynamic valore) =>
    RegExp(r'^GB\d{12}$').hasMatch((valore ?? '').toString().replaceAll(RegExp(r'[\s.\-]'), '').toUpperCase());

class _Riga extends StatelessWidget {
  const _Riga(this.etichetta, this.valore, {this.stretta = false, this.colore, this.grassettoPrimaRiga = false});

  /// Nota 434 V50 V35: nell'indirizzo il nome in grassetto
  final bool grassettoPrimaRiga;

  /// Colore del valore, es. EORI attivo o no
  final Color? colore;

  final String etichetta;
  final String valore;

  /// Nota 373 V23: righe vicine (indirizzi, ritiro, condizioni)
  final bool stretta;

  @override
  Widget build(BuildContext context) {
    final alta = stretta ? 1.3 : null;
    final stile = TextStyle(fontSize: 14, height: alta, color: colore);
    // Nota 434 V50 V35: valore mancante «–»
    final testo = valore.isEmpty ? '–' : valore;
    final a = testo.indexOf('\n');
    return Padding(
      padding: EdgeInsets.symmetric(vertical: stretta ? 1.5 : 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Nota 434 V50 V36 V2: colonna etichette piu' stretta, il valore (es. codice fiscale) sta intero
        SizedBox(width: 118, child: Text(etichetta, style: TextStyle(color: Stile.grigio, fontSize: 14, height: alta))),
        const SizedBox(width: 8),
        Expanded(
          child: grassettoPrimaRiga && valore.isNotEmpty
              ? Text.rich(
                  TextSpan(children: [
                    TextSpan(text: a < 0 ? testo : testo.substring(0, a), style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (a >= 0) TextSpan(text: testo.substring(a)),
                  ]),
                  style: stile)
              : Text(testo, style: stile),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------- rubrica

/// Nota 510 V8/V9: con [staff] e' la sezione Contatti di admin e operatori: tutti i contatti del
/// gestionale, ricerca sul server, niente «+»; per i clienti non cambia niente.
class SchermataRubrica extends StatefulWidget {
  const SchermataRubrica({super.key, required this.codiceCliente, this.staff = false});

  final bool staff;

  /// La propria scheda sta in «La mia scheda»: qui non compare
  final String codiceCliente;

  @override
  State<SchermataRubrica> createState() => _SchermataRubricaState();
}

class _SchermataRubricaState extends State<SchermataRubrica> {
  List<Map<String, dynamic>> _contatti = [];
  String _cerca = '';
  bool _attesa = true;

  /// Staff: ricerca sul server, con un attimo di ritardo mentre si scrive
  Timer? _ritardo;
  int _totaleStaff = 0;

  /// Nota 550: lo staff riceve 50 contatti alla volta; scorrendo in fondo arrivano i successivi,
  /// con la stessa ricerca. [_giro] scarta le risposte di una ricerca gia' cambiata.
  int _pagina = 1;
  int _pagine = 1;
  bool _altriAttesa = false;
  int _giro = 0;

  @override
  void dispose() {
    _ritardo?.cancel();
    super.dispose();
  }

  void _cercaCambiata(String v) {
    setState(() => _cerca = v.trim());
    if (!widget.staff) return;
    _ritardo?.cancel();
    _ritardo = Timer(const Duration(milliseconds: 400), _carica);
  }

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final giro = ++_giro;
    setState(() {
      _attesa = true;
      _altriAttesa = false;
    });
    try {
      if (widget.staff) {
        final r = await Api.contattiStaff(_cerca);
        if (!mounted || giro != _giro) return;
        setState(() {
          _contatti = ((r['contatti'] as List?) ?? []).cast<Map<String, dynamic>>();
          _totaleStaff = (r['totale'] as int?) ?? _contatti.length;
          _pagina = (r['pagina'] as int?) ?? 1;
          _pagine = (r['pagine'] as int?) ?? 1;
        });
        return;
      }
      final r = await Api.rubrica();
      if (!mounted) return;
      setState(() => _contatti = r
          .where((c) => c['tipo'] != 'indirizzo' && _testo(c['codice']).toUpperCase() != widget.codiceCliente.toUpperCase())
          .toList());
    } on ErroreApi catch (e) {
      if (mounted && giro == _giro) await _esitoErrore(context, e);
    } finally {
      if (mounted && giro == _giro) setState(() => _attesa = false);
    }
  }

  /// Nota 550: i 50 contatti successivi, arrivati in fondo all'elenco (stessa ricerca)
  Future<void> _altri() async {
    if (!widget.staff || _attesa || _altriAttesa || _pagina >= _pagine) return;
    final giro = _giro;
    setState(() => _altriAttesa = true);
    try {
      final r = await Api.contattiStaff(_cerca, pagina: _pagina + 1);
      if (!mounted || giro != _giro) return;
      final gia = _contatti.map((c) => c['id']).toSet();
      setState(() {
        _contatti = [
          ..._contatti,
          ...((r['contatti'] as List?) ?? []).cast<Map<String, dynamic>>().where((c) => !gia.contains(c['id'])),
        ];
        _pagina = (r['pagina'] as int?) ?? _pagina + 1;
        _pagine = (r['pagine'] as int?) ?? _pagina;
        _totaleStaff = (r['totale'] as int?) ?? _totaleStaff;
      });
    } on ErroreApi catch (e) {
      if (mounted && giro == _giro) await _esitoErrore(context, e);
    } finally {
      if (mounted && giro == _giro) setState(() => _altriAttesa = false);
    }
  }

  /// 24.11.26: un contatto esistente si apre solo da leggere; il «+» apre il modulo vuoto
  Future<void> _apri({Map<String, dynamic>? contatto}) async {
    final cambiato = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => contatto == null
            ? const SchermataContatto(iniziale: {}, propria: false)
            : SchermataContattoLettura(contatto: contatto, staff: widget.staff)));
    if (cambiato == true) _carica();
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final q = _cerca.toLowerCase();
    // lo staff cerca sul server: qui arrivano gia' i contatti trovati
    final elenco = _contatti
        .where((c) =>
            q.isEmpty || widget.staff ||
            [c['societa_op'], c['contatto'], c['citta_op'], c['indirizzo_op']].any((v) => _testo(v).toLowerCase().contains(q)))
        .toList();
    return Scaffold(
      appBar: barraApp(context,
          titolo: widget.staff ? TestiAdmin.t('contatti') : t.t('rubrica'),
          azioni: widget.staff ? const [LenteTrova()] : null),
      // Nota 434 V50 V35: «+» verde in rilievo
      floatingActionButton: widget.staff ? null : Tooltip(
        message: t.t('nuovo_contatto'),
        child: PulsanteInRilievo(
          larghezza: 50,
          altezza: 50,
          padding: EdgeInsets.zero,
          onPressed: () => _apri(),
          child: const Icon(Icons.add, size: 28),
        ),
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              decoration: InputDecoration(isDense: true, prefixIcon: const Icon(Icons.search), hintText: t.t('cerca_rubrica')),
              onChanged: _cercaCambiata,
            ),
          ),
          // Nota 550: quanti se ne vedono su quanti ce ne sono («50 di 4.120»)
          if (widget.staff && !_attesa && _totaleStaff > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(TestiAdmin.xDiY(_contatti.length, _totaleStaff),
                    style: TextStyle(color: Stile.grigio, fontSize: 12)),
              ),
            ),
          Expanded(
            child: _attesa
                ? const Center(child: CircularProgressIndicator())
                : elenco.isEmpty
                    ? Center(child: Text(t.t('rubrica_vuota'), style: TextStyle(color: Stile.grigio)))
                    : RefreshIndicator(
                        onRefresh: _carica,
                        // Nota 550: in fondo all'elenco si caricano i 50 successivi
                        child: NotificationListener<ScrollNotification>(
                        onNotification: (n) {
                          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _altri();
                          return false;
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                          itemCount: elenco.length + (widget.staff && _pagina < _pagine ? 1 : 0),
                          separatorBuilder: (_, __) => Divider(height: 1, color: context.colori.bordo),
                          itemBuilder: (_, i) {
                            if (i == elenco.length) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 20),
                                child: Center(
                                    child: SizedBox(
                                        width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
                              );
                            }
                            final c = elenco[i];
                            // Nota 434 V50 V35: nome leggermente in grassetto, sotto in grigio referente · citta' · nazione
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              minVerticalPadding: 12,
                              // Nota 550: il codice del contatto in verde accanto al nome
                              title: NomeConCodice(
                                  nome: Api.nomeProprio(_testo(c['societa_op'])),
                                  codice: _testo(c['codice']),
                                  stile: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                [Api.nomeProprio(_testo(c['contatto'])), Api.nomeProprio(_testo(c['citta_op'])), _testo(c['codice_nazione_op'])]
                                    .where((v) => v.isNotEmpty)
                                    .join(' · '),
                                style: TextStyle(color: Stile.grigio, fontSize: 13),
                              ),
                              trailing: Icon(Icons.chevron_right, color: Stile.grigio, size: 20),
                              onTap: () => _apri(contatto: c),
                            );
                          },
                        ),
                        ),
                      ),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------- contatto in lettura

/// 24.11.26: dalla rubrica il contatto si apre solo da leggere, impostato come «La mia scheda»;
/// la matita apre la modifica, il cestino lo elimina, sotto «Spedisci a questo indirizzo».
///
/// Nota 510 V8/V9: con [staff] la stessa scheda per admin e operatori: dati completi dal gestionale,
/// telefono ed email si toccano (chiamata, email), niente matita e cestino; sotto Spedisci e
/// Preventivo, che partono con questo cliente gia' scelto.
class SchermataContattoLettura extends StatefulWidget {
  const SchermataContattoLettura({super.key, required this.contatto, this.staff = false});

  final Map<String, dynamic> contatto;
  final bool staff;

  @override
  State<SchermataContattoLettura> createState() => _SchermataContattoLetturaState();
}

class _SchermataContattoLetturaState extends State<SchermataContattoLettura> {
  late Map<String, dynamic> _c = widget.contatto;

  /// Qualcosa e' cambiato: all'uscita la rubrica si ricarica
  bool _cambiato = false;

  int get _id => _c['id'] as int;

  @override
  void initState() {
    super.initState();
    if (widget.staff) _caricaStaff();
  }

  /// Staff: la scheda completa del contatto (indirizzo, ritiro abituale) dal gestionale
  Future<void> _caricaStaff() async {
    try {
      final c = await Api.contattoStaff(_testo(_c['codice']));
      if (mounted && c.isNotEmpty) setState(() => _c = {..._c, ...c});
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  /// Telefono ed email della scheda dello staff: si toccano per chiamare o scrivere
  Widget _rigaDaToccare(String etichetta, String valore, Uri Function(String) indirizzo) => InkWell(
        onTap: valore.isEmpty ? null : () => launchUrl(indirizzo(valore)),
        child: _Riga(etichetta, valore, stretta: true, colore: valore.isEmpty ? null : Stile.verdeTesto),
      );

  Future<void> _modifica() async {
    final salvato = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => SchermataContatto(id: _id, iniziale: _c, propria: false)));
    if (salvato != true || !mounted) return;
    _cambiato = true;
    try {
      final nuovo = (await Api.rubrica()).where((c) => c['tipo'] != 'indirizzo' && c['id'] == _id).firstOrNull;
      if (mounted && nuovo != null) setState(() => _c = nuovo);
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  /// Nota 617 V3: modifica dello staff; salvato, si rilegge la scheda dal gestionale
  Future<void> _modificaStaff() async {
    final salvato = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => SchermataContatto(id: _id, iniziale: _c, propria: false, staff: true)));
    if (salvato != true || !mounted) return;
    _cambiato = true;
    await _caricaStaff();
  }

  Future<void> _elimina() async {
    final t = Testi.di(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(t.t('conferma_elimina_contatto'), textAlign: TextAlign.center),
        actions: [_dueBottoni(c, t.t('annulla'), t.t('elimina'), rosso: true)],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.eliminaContatto(_id);
      if (mounted) Navigator.of(context).pop(true);
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  /// Nota 617 V3: pulsante della scheda dello staff. [ricevi]: icona rivolta a sinistra, dopo la scritta
  Widget _pulsanteContatto(String testo, bool ricevi, Widget Function() apri, {bool bordo = false}) {
    final icona = ricevi ? Transform.flip(flipX: true, child: const Icon(Icons.send, size: 18)) : const Icon(Icons.send, size: 18);
    final riga = Row(mainAxisSize: MainAxisSize.min, children: [
      if (!ricevi) ...[icona, const SizedBox(width: 10)],
      Flexible(child: Text(testo, style: const TextStyle(fontSize: 16), overflow: TextOverflow.ellipsis)),
      if (ricevi) ...[const SizedBox(width: 10), icona],
    ]);
    void vai() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => apri()));
    if (bordo) {
      return SizedBox(
        height: 48,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
              foregroundColor: Stile.verdeTesto,
              side: const BorderSide(color: Stile.verde),
              shape: const RoundedRectangleBorder(borderRadius: Stile.angoli)),
          onPressed: vai,
          child: riga,
        ),
      );
    }
    return PulsanteInRilievo(altezza: 48, onPressed: vai, child: riga);
  }

  /// Apre la nuova spedizione col destinatario gia' compilato da questo contatto
  void _spedisci() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataNuovaSpedizione(daPreventivo: {
            'dest': {'contatto': _c}
          })));

  /// Nota 434 V50 V35: apre la nuova spedizione col MITTENTE compilato da questo contatto
  /// (stesso precompilato del preventivo: 'mitt' con il contatto della rubrica)
  void _ricevi() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataNuovaSpedizione(daPreventivo: {
            'mitt': {'contatto': _c}
          })));

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final c = _c;
    String v(String k) => _testo(c[k] ?? (k == 'resp_settore_op' ? c['contatto'] : null));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) Navigator.of(context).pop(_cambiato);
      },
      child: Scaffold(
        appBar: barraApp(context, titolo: t.t('contatto'), azioni: widget.staff ? const [LenteTrova()] : null),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            // Nota 434 V50 V35: nome in verde, matita arancione e cestino rosso
            Row(children: [
              Expanded(
                // Nota 550: anche nella scheda aperta il codice accanto al nome
                child: NomeConCodice(
                    nome: Api.nomeProprio(v('societa_op')),
                    codice: v('codice'),
                    stile: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              // Nota 617 V3: lo staff modifica il contatto come nel gestionale (permesso del form contatto)
              if (widget.staff && HomeStaff.modificaContatti)
                IconButton(tooltip: TestiAdmin.t('modifica_contatto'), icon: const Icon(Icons.edit, color: Stile.matita), onPressed: _modificaStaff),
              if (!widget.staff) ...[
                IconButton(tooltip: t.t('modifica'), icon: const Icon(Icons.edit, color: Stile.matita), onPressed: _modifica),
                IconButton(
                    tooltip: t.t('elimina'), icon: const Icon(Icons.delete_outline, color: Stile.cestino), onPressed: _elimina),
              ],
            ]),
            const SizedBox(height: 8),
            _Sottotitolo(t.t('indirizzo_operativo'), primo: true),
            _Riga(t.t('indirizzo'), _SchermataMioProfiloState._blocco(c, 'op'), stretta: true, grassettoPrimaRiga: true),
            const SizedBox(height: 4),
            _Riga(t.t('referente'), v('resp_settore_op'), stretta: true),
            if (widget.staff) ...[
              _rigaDaToccare(t.t('telefono'), v('telefono_op'), (n) => Uri(scheme: 'tel', path: n.replaceAll(' ', ''))),
              _rigaDaToccare(t.t('email_campo'), v('email_op').toLowerCase(), (e) => Uri(scheme: 'mailto', path: e)),
            ] else ...[
              _Riga(t.t('telefono'), v('telefono_op'), stretta: true),
              _Riga(t.t('email_campo'), v('email_op').toLowerCase(), stretta: true),
            ],
            _Sottotitolo(t.t('ritiro_abituale')),
            _Riga(t.t('mattino'),
                _SchermataMioProfiloState._fascia(c['ritiro_ora_mattino_dalle'], c['ritiro_ora_mattino_alle']),
                stretta: true),
            _Riga(t.t('pomeriggio'),
                _SchermataMioProfiloState._fascia(c['ritiro_ora_pomeriggio_dalle'], c['ritiro_ora_pomeriggio_alle']),
                stretta: true),
            _Riga(t.t('pronti_dalle'), v('ritiro_ora_pronti_dalle'), stretta: true),
            _Riga(t.t('punto_ritiro'), v('ritiro_punto'), stretta: true),
            _Riga(t.t('note_ritiro'), v('ritiro_istruzioni_note'), stretta: true),
            const SizedBox(height: 28),
            // Nota 617 V3: due sole scelte, come i pulsanti della mappa: «Spedisci» (il contatto e' il
            // destinatario) e «Ricevi» (il contatto e' il mittente), per la spedizione e per il preventivo
            if (widget.staff) ...[
              // Nota 510 V30: con «Genera» spento niente spedizioni, resta il Preventivo
              if (HomeStaff.puoSpedire) ...[
                Text(TestiAdmin.t('nuova_spedizione'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: _pulsanteContatto(TestiAdmin.t('spedisci'), false, () => HomeStaff.spedisciA(_c))),
                  const SizedBox(width: 12),
                  Expanded(child: _pulsanteContatto(TestiAdmin.t('ricevi'), true, () => HomeStaff.riceviDa(_c))),
                ]),
                const SizedBox(height: 18),
              ],
              Text(TestiAdmin.t('preventivo'), style: TextStyle(color: Stile.grigio, fontSize: 13)),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: _pulsanteContatto(TestiAdmin.t('spedisci'), false, () => HomeStaff.preventivoA(_c), bordo: true)),
                const SizedBox(width: 12),
                Expanded(child: _pulsanteContatto(TestiAdmin.t('ricevi'), true, () => HomeStaff.preventivoDa(_c), bordo: true)),
              ]),
            ] else ...[
            // Nota 434 V50 V35: due pulsanti verdi in rilievo, uno sotto l'altro
            PulsanteInRilievo(
              altezza: 48,
              onPressed: _spedisci,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.send, size: 20),
                const SizedBox(width: 14),
                Flexible(
                    child: Text(t.t('spedisci_a_contatto'), style: const TextStyle(fontSize: 16))),
              ]),
            ),
            const SizedBox(height: 14),
            // «Ricevi da questo indirizzo» (nuovo): icona a destra della scritta, rivolta a sinistra
            PulsanteInRilievo(
              altezza: 48,
              onPressed: _ricevi,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(
                    child: Text(t.t('ricevi_da_contatto'), style: const TextStyle(fontSize: 16))),
                const SizedBox(width: 14),
                Transform.flip(flipX: true, child: const Icon(Icons.send, size: 20)),
              ]),
            ),
            ],
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------- modulo contatto

/// Indirizzo e ritiro di un contatto: la propria scheda o una voce della rubrica (nuova o esistente).
/// Si salvano solo i campi cambiati, come sul sito; il server fa gli stessi controlli.
class SchermataContatto extends StatefulWidget {
  const SchermataContatto({super.key, this.id, required this.iniziale, required this.propria, this.staff = false});

  final int? id;

  /// Nota 617 V3: admin o operatore che modifica un contatto del gestionale (niente cestino)
  final bool staff;
  final Map<String, dynamic> iniziale;
  final bool propria;

  @override
  State<SchermataContatto> createState() => _SchermataContattoState();
}

const _campiTesto = [
  'societa_op', 'resp_settore_op', 'indirizzo_op', 'indirizzo2_op', 'cap_op', 'citta_op', 'provincia_op',
  'telefono_op', 'email_op', 'ritiro_ora_mattino_dalle', 'ritiro_ora_mattino_alle', 'ritiro_ora_pomeriggio_dalle',
  'ritiro_ora_pomeriggio_alle', 'ritiro_ora_pronti_dalle', 'ritiro_punto', 'ritiro_istruzioni_note',
];

class _SchermataContattoState extends State<SchermataContatto> {
  late final Map<String, TextEditingController> _campi = {
    for (final k in _campiTesto)
      // la rubrica chiama il referente «contatto»
      k: TextEditingController(text: _testo(widget.iniziale[k] ?? (k == 'resp_settore_op' ? widget.iniziale['contatto'] : null))),
  };
  late String _nazione = _testo(widget.iniziale['nazione_op']);
  late String _codiceNazione = _testo(widget.iniziale['codice_nazione_op']).toUpperCase();
  List<Map<String, dynamic>>? _nazioni;
  bool _attesa = false;

  /// Nota 550 V2: CAP e citta' d'accordo anche nella rubrica e nella propria scheda
  late final _accordo = AccordoCapCitta(
      cap: _campi['cap_op']!,
      citta: _campi['citta_op']!,
      provincia: _campi['provincia_op'],
      nazione: () => _codiceNazione,
      testoNonTrovato: () => Testi.di(context).t('cap_non_trovato'), // nota 725 V5
      sbagliati: (messaggio, _) => _avviso(context, messaggio));

  @override
  void dispose() {
    _accordo.dispose();
    for (final c in _campi.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _scegliNazione() async {
    try {
      _nazioni ??= await Api.nazioni();
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
      return;
    }
    if (!mounted) return;
    final n = await SceltaNazione.apri(context, _nazioni!);
    if (n == null) return;
    setState(() {
      _nazione = '${n['nome']}';
      _codiceNazione = '${n['codice']}'.toUpperCase();
    });
  }

  Future<void> _salva() async {
    final t = Testi.di(context);
    FocusScope.of(context).unfocus();
    final valori = {for (final e in _campi.entries) e.key: e.value.text.trim()}
      ..['email_op'] = _campi['email_op']!.text.trim().toLowerCase()
      ..['provincia_op'] = _campi['provincia_op']!.text.trim().toUpperCase()
      ..['nazione_op'] = _nazione
      ..['codice_nazione_op'] = _codiceNazione;
    // Nota 434 V21: email e telefono obbligatori (lo controlla anche il server).
    // Nota 434 V50 V56: nella propria scheda il telefono e' facoltativo, resta solo l'email
    if (widget.propria && valori['email_op']!.isEmpty) {
      _avviso(context, t.t('email_obbligatoria'));
      return;
    }
    if (!widget.propria && (valori['telefono_op']!.isEmpty || valori['email_op']!.isEmpty)) {
      _avviso(context, t.t('email_telefono_obbligatori'));
      return;
    }
    setState(() => _attesa = true);
    // Nota 550 V2: solo se CAP, citta' o nazione sono nuovi o cambiati: un contatto vecchio si
    // corregge (telefono, email...) anche se il suo CAP non torna
    final localitaCambiata = widget.id == null ||
        const ['cap_op', 'citta_op', 'codice_nazione_op'].any((k) => valori[k] != _testo(widget.iniziale[k]));
    if (localitaCambiata && !await _accordo.controlla()) {
      if (mounted) setState(() => _attesa = false);
      return;
    }
    if (!mounted) return;
    try {
      if (widget.id == null) {
        final r = await Api.nuovoContatto(valori);
        if (r['exists'] == true) throw ErroreApi('contatto_esistente', 400, r['error'] as String?);
      } else {
        final cambiati = {
          for (final e in valori.entries)
            if (e.value != _testo(widget.iniziale[e.key] ?? (e.key == 'resp_settore_op' ? widget.iniziale['contatto'] : null)))
              e.key: e.value
        };
        if (cambiati.isEmpty) {
          if (mounted) Navigator.of(context).pop(false);
          return;
        }
        if (widget.staff) {
          await Api.aggiornaContattoStaff(widget.id!, cambiati); // nota 617 V3
        } else {
          await Api.aggiornaContatto(widget.id!, cambiati);
        }
      }
      if (!mounted) return;
      _avviso(context, t.t('salvato'));
      Navigator.of(context).pop(true);
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  Future<void> _elimina() async {
    final t = Testi.di(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(t.t('conferma_elimina_contatto'), textAlign: TextAlign.center),
        actions: [_dueBottoni(c, t.t('annulla'), t.t('elimina'), rosso: true)],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.eliminaContatto(widget.id!);
      if (mounted) Navigator.of(context).pop(true);
    } on ErroreApi catch (e) {
      if (mounted) await _esitoErrore(context, e);
    }
  }

  Widget _campo(String chiave, String etichetta,
          {TextInputType? tastiera, bool ora = false, List<TextInputFormatter>? formati, int? massimo, FocusNode? focus, VoidCallback? cambiato}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _campi[chiave],
          focusNode: focus,
          keyboardType: tastiera,
          inputFormatters: formati,
          maxLength: massimo,
          onChanged: cambiato == null ? null : (_) => cambiato(),
          decoration: InputDecoration(labelText: etichetta, hintText: ora ? 'hh:mm' : null, counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    return Scaffold(
      appBar: barraApp(
        context,
        titolo: widget.propria
            ? t.t('la_mia_scheda')
            : widget.id == null
                ? t.t('nuovo_contatto')
                : t.t('contatto'),
        azioni: [
          if (!widget.propria && widget.id != null && !widget.staff)
            IconButton(tooltip: t.t('elimina'), icon: const Icon(Icons.delete_outline), onPressed: _elimina),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          _campo('societa_op', t.t('societa')),
          _campo('resp_settore_op', t.t('referente')),
          // Nota 434 V22: Nazione, Indirizzo (suggerimenti di Google nella nazione scelta), Citta', CAP e Provincia
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: _scegliNazione,
              child: InputDecorator(
                decoration: InputDecoration(labelText: t.t('nazione'), suffixIcon: const Icon(Icons.arrow_drop_down)),
                child: Text(_nazione.isEmpty ? '' : '$_nazione${_codiceNazione.isEmpty ? '' : ' ($_codiceNazione)'}'),
              ),
            ),
          ),
          IndirizzoGoogle(
            controller: _campi['indirizzo_op']!,
            codiceNazione: _codiceNazione,
            citta: _campi['citta_op'],
            campo: (controller, focus) => _campo('indirizzo_op', t.t('indirizzo'), focus: focus),
            scelto: (d) => setState(() {
              String v(String k) => '${d[k] ?? ''}'.trim();
              if (v('indirizzo').isNotEmpty) _campi['indirizzo_op']!.text = v('indirizzo');
              if (v('citta').isNotEmpty) _campi['citta_op']!.text = v('citta');
              if (v('cap').isNotEmpty) _campi['cap_op']!.text = v('cap');
              final prov = v('provincia');
              _campi['provincia_op']!.text = prov.length > 3 ? '' : prov.toUpperCase();
            }),
          ),
          _campo('indirizzo2_op', t.t('indirizzo_2')),
          // Nota 550 V2: Citta' e CAP coi suggerimenti, come nel preventivo
          IndirizzoGoogle(
            controller: _campi['citta_op']!,
            codiceNazione: _codiceNazione,
            localita: true,
            cap: _accordo.capFiltro,
            campo: (_, focus) => _campo('citta_op', t.t('citta'), focus: focus),
            scelto: (d) => _accordo.scelta(d, daCitta: true),
          ),
          // Nota 434 V21: CAP (fino a 10 caratteri, senza spazi) e provincia (3) sulla stessa riga
          Row(children: [
            Expanded(
              child: IndirizzoGoogle(
                controller: _campi['cap_op']!,
                codiceNazione: _codiceNazione,
                localita: true,
                campo: (_, focus) => AvvisoCap(avviso: _accordo.avviso, child: _campo('cap_op', t.t('cap'),
                    formati: [CampoCap.senzaSpazi], massimo: 10, focus: focus, cambiato: _accordo.capScritto)),
                scelto: (d) => _accordo.scelta(d, daCitta: false),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(width: 96, child: _campo('provincia_op', t.t('prov'), massimo: 3)),
          ]),
          AvvisoCapScritta(avviso: _accordo.avviso), // nota 725 V3
          _campo('telefono_op', t.t('telefono'), tastiera: TextInputType.phone),
          _campo('email_op', t.t('email_campo'), tastiera: TextInputType.emailAddress),
          const SizedBox(height: 8),
          Text(t.t('ritiro_abituale'), style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: _campo('ritiro_ora_mattino_dalle', '${t.t('mattino')} ${t.t('dalle')}', ora: true)),
            const SizedBox(width: 12),
            Expanded(child: _campo('ritiro_ora_mattino_alle', t.t('alle'), ora: true)),
          ]),
          Row(children: [
            Expanded(child: _campo('ritiro_ora_pomeriggio_dalle', '${t.t('pomeriggio')} ${t.t('dalle')}', ora: true)),
            const SizedBox(width: 12),
            Expanded(child: _campo('ritiro_ora_pomeriggio_alle', t.t('alle'), ora: true)),
          ]),
          _campo('ritiro_ora_pronti_dalle', t.t('pronti_dalle'), ora: true),
          _campo('ritiro_punto', t.t('punto_ritiro')),
          _campo('ritiro_istruzioni_note', t.t('note_ritiro')),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _attesa ? null : _salva,
            child: _attesa
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(t.t('salva')),
          ),
        ]),
      ),
    );
  }
}

/// Nota 373 V11: Face ID / impronta si attivano anche da qui, non solo alla prima entrata.
/// Se il telefono non li offre si dice perche'.
class _InterruttoreBiometria extends StatefulWidget {
  const _InterruttoreBiometria();

  @override
  State<_InterruttoreBiometria> createState() => _InterruttoreBiometriaState();
}

class _InterruttoreBiometriaState extends State<_InterruttoreBiometria> {
  bool _attivo = false;
  bool _pronto = false;

  @override
  void initState() {
    super.initState();
    Biometria.scelta().then((v) {
      if (mounted) {
        setState(() {
          _attivo = v == 'si';
          _pronto = true;
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => _pronto = true);
    });
  }

  Future<void> _cambia(bool attiva) async {
    final t = Testi.di(context);
    void avviso(String testo) =>
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo, textAlign: TextAlign.center)));
    if (!attiva) {
      await Biometria.salvaScelta(false);
      if (mounted) setState(() => _attivo = false);
      return;
    }
    if (!await Biometria.disponibile()) {
      if (mounted) avviso(t.t('biometria_non_disponibile'));
      return;
    }
    if (!mounted) return;
    final ok = await Biometria.sblocca(t);
    await Biometria.salvaScelta(ok);
    if (!mounted) return;
    setState(() => _attivo = ok);
    if (!ok && Biometria.ultimoErrore != null) avviso(Biometria.ultimoErrore!);
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    // Nota 434 V50 V35: come le altre righe del profilo (icona verde, scritta, interruttore verde)
    return Row(children: [
      Icon(Icons.fingerprint, color: Stile.verdeTesto, size: 22),
      const SizedBox(width: 16),
      Expanded(child: Text(t.t('accesso_biometrico'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
      Switch(
        activeThumbColor: Colors.white,
        activeTrackColor: context.temaScuro ? Stile.verde : Stile.verdePulsanti,
        // nota 434 V50 V36 V2: niente bordo grigio attorno all'interruttore spento
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        value: _attivo,
        onChanged: _pronto ? _cambia : null,
      ),
    ]);
  }
}
