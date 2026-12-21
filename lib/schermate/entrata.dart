import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import '../admin/home_staff.dart';
import '../admin/testi_admin.dart';
import '../servizi/api.dart';
import '../servizi/apple.dart';
import '../servizi/biometria.dart';
import '../servizi/google.dart';
import 'collega_account.dart';
import 'completa_registrazione.dart';
import 'spedizione_ospite.dart' show richiestaCreaAccount;
import '../servizi/lingua.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/barra.dart';
import 'profilo.dart';
import 'preventivo.dart';
import 'recupero_password.dart';
import 'traccia_pubblica.dart';
import '../widget/scelta_tema.dart';
import '../widget/lettore_codice.dart';
import '../widget/menu_ospite.dart';
import '../widget/scelta_lingua.dart';
import '../servizi/chiave.dart';

/// Schermata di entrata: email (o nome utente) e password.
class SchermataEntrata extends StatefulWidget {
  const SchermataEntrata({super.key});

  @override
  State<SchermataEntrata> createState() => _SchermataEntrataState();
}

class _SchermataEntrataState extends State<SchermataEntrata> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool _attesa = false;
  /// 'google' o 'apple' mentre si entra con loro
  String? _esterno;
  bool _nascosta = true;
  String? _errore;

  /// Nota 434 V20: i campi email e password si aprono con «Accedi con email e password»
  bool _conEmail = false;
  final _focusPassword = FocusNode();

  /// Nota 510 V26: il pulsante sotto la password, per far scorrere la pagina fin li'
  final _chiaveAccedi = GlobalKey();
  final _traccia = TextEditingController();

  /// Nota 434 V29: una delle immagini dello slider della home del sito, a caso a ogni apertura.
  /// A = sfondo dietro la frase (quella in uso), B = testata in alto che sfuma nello sfondo.
  static const _variante = String.fromEnvironment('INGRESSO', defaultValue: 'A');
  String? _immagine;

  /// Nota 434 V28: dopo una spedizione da ospite il cliente ha scelto «Crea l'account»
  void _proponiAccount() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(Testi.di(context).t('scegli_come_creare_account'), textAlign: TextAlign.center)));
  }

  @override
  void initState() {
    super.initState();
    richiestaCreaAccount.addListener(_proponiAccount);
    // solo per le foto delle prove: --dart-define=INGRESSO_IMMAGINE=<indirizzo>
    const prova = String.fromEnvironment('INGRESSO_IMMAGINE');
    if (prova.isNotEmpty) _immagine = prova;
    Api.immaginiIngresso().then((elenco) {
      if (mounted && elenco.isNotEmpty) setState(() => _immagine = elenco[Random().nextInt(elenco.length)]);
    }).catchError((_) {});
    // Nota 373 V11: l'app ricorda con chi si era entrati l'ultima volta
    ArchivioChiave.ultimoLogin().then((v) {
      if (mounted && v != null && _login.text.isEmpty) setState(() => _login.text = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    richiestaCreaAccount.removeListener(_proponiAccount);
    _focusPassword.dispose();
    _login.dispose();
    _password.dispose();
    _traccia.dispose();
    super.dispose();
  }

  Future<void> _entra() async {
    final testi = Testi.di(context);
    setState(() {
      _attesa = true;
      _errore = null;
    });
    try {
      final utente = await Api.entra(_login.text, _password.text, testi.lingua);
      try {
        await ArchivioChiave.salvaLogin(_login.text.trim());
      } catch (_) {}
      if (!mounted) return;
      if (const {'admin', 'operatore'}.contains('${utente['ruolo'] ?? ''}')) {
        await _entraStaff(testi);
        return;
      }
      await _proponiBiometria(testi);
      if (!mounted) return;
      await _proponiCollegamento(testi, utente);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SchermataProfilo()));
    } on ErroreApi catch (e) {
      setState(() => _errore = testi.errore(e.codice));
    } catch (_) {
      setState(() => _errore = testi.errore('generico'));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Accedi con Google (nota 373 V41) o con Apple (V43, solo iPhone). Se l'account non e'
  /// ancora di un cliente, si collega una volta con email e password (SchermataCollegaAccount).
  Future<void> _entraConEsterno(String fornitore) async {
    final testi = Testi.di(context);
    setState(() {
      _esterno = fornitore;
      _errore = null;
    });
    try {
      Map<String, dynamic>? credenziali;
      if (fornitore == 'apple') {
        final c = await AccessoApple.credenziali();
        if (c != null) credenziali = {'id_token': c.gettone, 'codice': c.codice, 'nome': c.nome};
      } else {
        final gettone = await AccessoGoogle.gettone();
        if (gettone != null) credenziali = {'id_token': gettone};
      }
      if (credenziali == null || !mounted) return;
      final cred = credenziali;
      Future<void> chiama({bool nuovo = false}) => fornitore == 'apple'
          ? Api.entraApple(cred, testi.lingua, nuovo: nuovo)
          : Api.entraGoogle(cred['id_token'] as String, testi.lingua, nuovo: nuovo);
      try {
        try {
          await chiama();
        } on ErroreApi catch (e) {
          // Nota 478 V3: email di nessun cliente (o nascosta da Apple): prima «Sei già cliente?»
          if (e.codice != 'gia_cliente' || !mounted) rethrow;
          final nascosta = ((e.corpo?['data'] as Map?)?['email_nascosta']) == true;
          final gia = await chiediGiaCliente(context, testi, nascosta);
          if (gia == null || !mounted) return;
          if (gia) {
            final collegato = await Navigator.of(context).push<bool>(MaterialPageRoute(
                builder: (_) => SchermataCollegaAccount(fornitore: fornitore, credenziali: cred)));
            if (collegato != true) return;
          } else {
            await chiama(nuovo: true);
          }
        }
      } on ErroreApi catch (e) {
        // Nota 434 V28: nessun cliente con quell'email: l'account e' stato creato, in attesa di
        // approvazione. Si chiedono i dati mancanti; intanto si puo' spedire senza account
        if (e.codice == 'da_completare' && mounted) {
          final d = (e.corpo?['data'] as Map?)?.cast<String, dynamic>() ?? {};
          await Navigator.of(context).push<bool>(MaterialPageRoute(
              builder: (_) => SchermataCompletaRegistrazione(
                  gettone: '${d['gettone'] ?? ''}', nome: '${d['nome'] ?? ''}', cognome: '${d['cognome'] ?? ''}')));
          return;
        }
        if (e.codice != 'da_collegare' || !mounted) rethrow;
        final dati = credenziali;
        final collegato = await Navigator.of(context).push<bool>(MaterialPageRoute(
            builder: (_) => SchermataCollegaAccount(fornitore: fornitore, credenziali: dati)));
        if (collegato != true) return;
      }
      if (!mounted) return;
      // Nota 638 V2: admin e operatori vanno nell'area dello staff, come con la password
      final staff = await ArchivioChiave.eStaff();
      if (!mounted) return;
      if (staff) {
        await _entraStaff(testi);
        return;
      }
      await _proponiBiometria(testi);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SchermataProfilo()));
    } on ErroreGoogle catch (e) {
      if (kDebugMode) debugPrint('🔐 Accedi con Google: $e'); // nota 434 V6: solo nelle prove
      if (mounted) {
        setState(() => _errore =
            testi.t(e.codice == 'non_disponibile' ? 'google_non_disponibile' : 'errore_google_non_valido'));
      }
    } on ErroreApple catch (e) {
      if (kDebugMode) debugPrint('🔐 Accedi con Apple: $e'); // nota 434 V6: solo nelle prove
      if (mounted) {
        setState(() => _errore =
            testi.t(e.codice == 'non_disponibile' ? 'apple_non_disponibile' : 'errore_apple_non_valido'));
      }
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = testi.errore(e.codice));
    } catch (_) {
      if (mounted) setState(() => _errore = testi.errore('generico'));
    } finally {
      if (mounted) setState(() => _esterno = null);
    }
  }

  /// Pulsante Apple (nota 373 V43): nero nel tema chiaro e bianco nel tema scuro, col logo.
  /// Nota 434 V30: fatto come quello di Google, cosi' i due stanno affiancati anche su un
  /// telefono piccolo (la scritta si rimpicciolisce invece di tagliarsi).
  Widget _pulsanteApple(Testi testi) {
    final occupato = _attesa || _esterno != null;
    final scuro = context.temaScuro;
    final fondo = scuro ? Colors.white : Colors.black;
    final testo = scuro ? Colors.black : Colors.white;
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: fondo,
        foregroundColor: testo,
        disabledBackgroundColor: fondo,
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        side: BorderSide.none,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      onPressed: occupato ? null : () => _entraConEsterno('apple'),
      child: _esterno == 'apple'
          ? SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: testo))
          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.apple, color: testo, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(testi.t('accedi_apple'),
                      maxLines: 1, style: TextStyle(color: testo, fontWeight: FontWeight.w500)),
                ),
              ),
            ]),
    );
  }

  /// Pulsante Google: bianco col bordo grigio nel tema chiaro, scuro nel tema scuro (regole di Google)
  Widget _pulsanteGoogle(Testi testi) {
    final scuro = context.temaScuro;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        // Nota 434 V20: nel tema scuro niente nero, il grigio unico col bordo sottile
        backgroundColor: scuro ? context.colori.card : Colors.white,
        foregroundColor: scuro ? Colors.white : const Color(0xFF1F1F1F),
        side: BorderSide(color: scuro ? context.colori.bordo : const Color(0xFF747775)),
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      onPressed: _attesa || _esterno != null ? null : () => _entraConEsterno('google'),
      child: _esterno == 'google'
          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset('assets/immagini/google_g.png', width: 20, height: 20),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(testi.t('accedi_google'), maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w500)),
                ),
              ),
            ]),
    );
  }

  /// Dopo la prima entrata: Face ID / impronta per le prossime aperture, se il telefono li ha.
  /// Nota 510 V3: per l'admin Face ID o impronta sono obbligatori: senza, la chiave appena creata
  /// si chiude e si resta all'entrata; con, si sblocca subito e si va alla home dello staff.
  /// Nota 677: l'operatore usa Face ID o impronta se il telefono li ha; se non li ha entra con email
  /// e password come i clienti, e alle prossime aperture niente sblocco.
  Future<void> _entraStaff(Testi testi) async {
    if (await ArchivioChiave.ruolo() == 'operatore') {
      await _entraOperatore(testi);
      return;
    }
    if (!await Biometria.disponibile()) {
      await Api.esci();
      if (mounted) setState(() => _errore = TestiAdmin.t('biometria_obbligatoria'));
      return;
    }
    if (!mounted) return;
    if (!await Biometria.sblocca(testi)) {
      await Api.esci();
      if (mounted) setState(() => _errore = Biometria.ultimoErrore ?? TestiAdmin.t('sblocco_obbligatorio'));
      return;
    }
    await Biometria.salvaScelta(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SchermataHomeStaff()));
  }

  /// Nota 677: operatore. Con Face ID o impronta sul telefono si sblocca come l'admin (annullato o non
  /// riconosciuto: si resta all'entrata); senza, la password appena scritta basta.
  Future<void> _entraOperatore(Testi testi) async {
    var usa = false;
    if (await Biometria.disponibile()) {
      if (!mounted) return;
      usa = await Biometria.sblocca(testi);
      if (!usa && !Biometria.ultimoNonDisponibile) {
        await Api.esci();
        if (mounted) setState(() => _errore = Biometria.ultimoErrore ?? TestiAdmin.t('sblocco_obbligatorio'));
        return;
      }
    }
    await Biometria.salvaScelta(usa);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SchermataHomeStaff()));
  }

  Future<void> _proponiBiometria(Testi testi) async {
    if (!await Biometria.disponibile()) return;
    if (!mounted) return;
    final si = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(testi.t('domanda_biometria'), textAlign: TextAlign.center),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Stile.verdeTesto,
                    side: BorderSide(color: Stile.bordoVerde),
                    shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(testi.t('no')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(testi.t('si')))),
            ],
          ),
        ],
      ),
    );
    // Si conferma subito con lo sblocco: cosi' si sa che funziona su questo telefono
    final usa = si == true && await Biometria.sblocca(testi);
    await Biometria.salvaScelta(usa);
    if (si == true && !usa && Biometria.ultimoErrore != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(Biometria.ultimoErrore!, textAlign: TextAlign.center)));
    }
  }

  /// Nota 478 V3 (proposta B): dopo il primo accesso con email e password, una volta per login,
  /// si propone di collegare Google (e Apple sull'iPhone) per entrare con un tocco le volte dopo.
  Future<void> _proponiCollegamento(Testi testi, Map<String, dynamic> utente) async {
    final login = _login.text.trim();
    if (login.isEmpty || utente['collegati'] is! List || (utente['collegati'] as List).isNotEmpty) return;
    try {
      if (await ArchivioChiave.propostaCollegamentoFatta(login)) return;
      await ArchivioChiave.segnaPropostaCollegamento(login);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final fornitore = await chiediCollegamento(context, testi, conApple: AccessoApple.previsto);
    if (fornitore == null || !mounted) return;
    String? avviso;
    try {
      Map<String, dynamic>? credenziali;
      if (fornitore == 'apple') {
        final c = await AccessoApple.credenziali();
        if (c != null) credenziali = {'id_token': c.gettone, 'codice': c.codice, 'nome': c.nome};
      } else {
        final gettone = await AccessoGoogle.gettone();
        if (gettone != null) credenziali = {'id_token': gettone};
      }
      if (credenziali == null) return;
      await Api.collegaEsterno(fornitore, credenziali);
      avviso = testi.t('collegamento_fatto');
    } on ErroreApi catch (e) {
      avviso = testi.errore(e.codice);
    } catch (_) {
      avviso = testi.errore('generico');
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(avviso, textAlign: TextAlign.center)));
    }
  }

  Future<void> _registrati(Testi testi) => apriRegistrazione(context);

  /// Nota 434 V20: la casella «Traccia una spedizione» apre il tracciamento col numero scritto
  void _cercaTraccia() {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SchermataTracciaPubblica(numero: _traccia.text.replaceAll(' ', '').trim())));
  }

  /// Nota 434 V28: numero letto con la fotocamera, poi il tracciamento
  Future<void> _leggiCodice() async {
    final numero = await LettoreCodice.apri(context);
    if (numero == null || !mounted) return;
    _traccia.text = numero;
    _cercaTraccia();
  }

  /// Pulsante verde grande (proposta V9): icona, titolo e una riga sotto
  Widget _pulsanteGrande(IconData icona, String titolo, String sotto, VoidCallback onTap, {Color? colore}) => Material(
        color: colore ?? Stile.verdePulsanti,
        borderRadius: Stile.angoli,
        child: InkWell(
          borderRadius: Stile.angoli,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              Icon(icona, color: Colors.white, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titolo, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(sotto, style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
      );

  // Nota 434 V29: senza riquadro e senza bordo
  Widget _riquadroTraccia(Testi testi) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(testi.t('traccia_spedizione'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: context.colori.testo)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _traccia,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                onSubmitted: (_) => _cercaTraccia(),
                decoration: InputDecoration(hintText: testi.t('awb_o_mos'), isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            // Nota 434 V28: fotocamera, legge il QR col MOS o il codice a barre del corriere
            SizedBox(
              width: 48,
              height: 48,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
                onPressed: _leggiCodice,
                child: Tooltip(message: testi.t('inquadra_codice'), child: const Icon(Icons.qr_code_scanner, size: 24)),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
                onPressed: _cercaTraccia,
                child: const Icon(Icons.search, size: 24),
              ),
            ),
          ]),
        ]),
      );

  /// Nota 434 V30: email o nome utente, poi «Accedi» fa comparire la password (e allora entra);
  /// sotto, Google e Apple uno accanto all'altro. Niente riquadro e niente titolo (V29).
  Widget _riquadroAccesso(Testi testi) {
    final occupato = _attesa || _esterno != null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _login,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textInputAction: _conEmail ? TextInputAction.next : TextInputAction.go,
          autofillHints: const [AutofillHints.username, AutofillHints.email],
          onSubmitted: (_) => _accedi(),
          decoration: InputDecoration(labelText: testi.t('email')),
        ),
        if (_conEmail) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            focusNode: _focusPassword,
            obscureText: _nascosta,
            autofillHints: const [AutofillHints.password],
            // Nota 510 V26: la tastiera non copre la password ne' il pulsante Accedi sotto
            scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 140),
            onSubmitted: (_) => occupato ? null : _entra(),
            decoration: InputDecoration(
              labelText: testi.t('password'),
              suffixIcon: IconButton(
                icon: Icon(_nascosta ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _nascosta = !_nascosta),
              ),
            ),
          ),
          // Nota 373 V37: stessa procedura della pagina del sito
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: Stile.verdeTesto),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => SchermataRecuperoPassword(email: _login.text))),
              child: Text(testi.t('password_dimenticata')),
            ),
          ),
        ] else
          const SizedBox(height: 12),
        ElevatedButton(
          key: _chiaveAccedi,
          style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: occupato ? null : _accedi,
          child: _attesa
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(testi.t('accedi'), style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _pulsanteGoogle(testi)),
          // Nota 373 V43: Apple solo su iPhone
          if (AccessoApple.previsto) ...[const SizedBox(width: 10), Expanded(child: _pulsanteApple(testi))],
        ]),
        if (_errore != null) ...[
          const SizedBox(height: 12),
          Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
        ],
      ]),
    );
  }

  /// Nota 510 V26: porta in vista password e Accedi (in fondo allo spazio libero sopra la tastiera)
  void _mostraPassword() {
    final c = _chiaveAccedi.currentContext;
    if (!mounted || c == null) return;
    Scrollable.ensureVisible(c,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
  }

  /// Primo tocco: compare la password; poi si entra
  void _accedi() {
    if (!_conEmail) {
      setState(() => _conEmail = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _focusPassword.requestFocus();
        // Nota 510 V26: la password compare subito visibile: la pagina scorre da sola fino al
        // pulsante Accedi sotto la password, di nuovo quando la tastiera si e' aperta
        _mostraPassword();
        Future.delayed(const Duration(milliseconds: 450), _mostraPassword);
      });
      return;
    }
    _entra();
  }

  @override
  Widget build(BuildContext context) {
    final testi = Testi.di(context);
    final larga = MediaQuery.of(context).size.width >= 700;
    // Nota 625: iPad in orizzontale, Registrati passa a destra sotto Google e Apple;
    // le due colonne cominciano e finiscono alla stessa altezza. In verticale non cambia niente.
    final orizzontale = larga && MediaQuery.of(context).orientation == Orientation.landscape;
    final registrati = _pulsanteGrande(
        Icons.person_add_alt, testi.t('registrati'), testi.t('registrati_sotto'), () => _registrati(testi),
        colore: Stile.blu);
    final sinistra = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _riquadroTraccia(testi),
      const SizedBox(height: 10),
      if (orizzontale) const Spacer(),
      _pulsanteGrande(Icons.calculate_outlined, testi.t('calcola_preventivo'), testi.t('preventivo_sotto'),
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SchermataPreventivo(pubblico: true)))),
      const SizedBox(height: 10),
      // Nota 434 V28: si spedisce e si paga con la carta senza account (dal preventivo pubblico)
      _pulsanteGrande(Icons.local_shipping_outlined, testi.t('spedisci_ora'), testi.t('spedisci_ora_sotto'),
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SchermataPreventivo(pubblico: true)))),
      if (!orizzontale) ...[
        const SizedBox(height: 10),
        // Nota 434 V29: blu come la barra in alto
        registrati,
      ],
    ]);
    return Scaffold(
      appBar: barraApp(context, azioni: [
        const PillolaLingua(scegli: LinguaApp.imposta),
        const SizedBox(width: 8),
        const InterruttoreTema(),
      ]),
      bottomNavigationBar: const MenuOspite(attiva: 2),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(0, _variante == 'B' && _immagine != null ? 0 : 18, 0, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_variante == 'B' && _immagine != null) _testata(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: larga ? 980 : 520),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _frase(testi),
              const SizedBox(height: 16),
              // Su iPad le due parti una accanto all'altra
              if (orizzontale)
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: sinistra),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _riquadroAccesso(testi),
                        const Spacer(),
                        const SizedBox(height: 10),
                        registrati,
                      ]),
                    ),
                  ]),
                )
              else if (larga)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: sinistra),
                  const SizedBox(width: 16),
                  Expanded(child: _riquadroAccesso(testi)),
                ])
              else ...[
                sinistra,
                const SizedBox(height: 12),
                _riquadroAccesso(testi),
              ],
            ]),
          ),
            ),
          ),
        ]),
      ),
    );
  }

  /// Frase dell'ingresso. Variante A: sull'immagine dello slider, scura per leggerla in bianco
  Widget _frase(Testi testi) {
    final testi2 = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(testi.t('ingresso_titolo'),
          style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              height: 1.25,
              color: _variante == 'A' && _immagine != null ? Colors.white : context.colori.testo)),
      const SizedBox(height: 6),
      Text(testi.t('ingresso_sotto'),
          style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: _variante == 'A' && _immagine != null ? Colors.white.withValues(alpha: 0.92) : Stile.grigio)),
    ]);
    if (_variante != 'A' || _immagine == null) return testi2;
    return ClipRRect(
      borderRadius: Stile.angoli,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 170),
        child: Stack(children: [
          Positioned.fill(
            child: Image.network(_immagine!, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Stile.blu)),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.05), Colors.black.withValues(alpha: 0.65)],
                ),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(16, 70, 16, 16), child: testi2),
        ]),
      ),
    );
  }

  /// Variante B: l'immagine dello slider in alto, larga quanto lo schermo, che sfuma nello sfondo
  Widget _testata() => SizedBox(
        height: 200,
        child: Stack(fit: StackFit.expand, children: [
          Image.network(_immagine!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.45, 1],
                colors: [context.colori.fondo.withValues(alpha: 0), context.colori.fondo],
              ),
            ),
          ),
        ]),
      );
}

/// Nota 434 V30: dall'app la registrazione si fa tutta nell'app (prima apriva la pagina
/// «Richiedi l'accesso» del sito, che resta per chi usa il sito). Sul server e' la stessa.
/// La usano la schermata di accesso e il preventivo senza account.
Future<void> apriRegistrazione(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SchermataCompletaRegistrazione()));

/// Nota 478 V3: «Sei già cliente?». true = «Sì, collega», false = «No, sono nuovo», null = chiuso.
Future<bool?> chiediGiaCliente(BuildContext context, Testi testi, bool emailNascosta) => showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        title: Text(testi.t('gia_cliente_domanda'), textAlign: TextAlign.center),
        content: Text(testi.t(emailNascosta ? 'gia_cliente_testo_apple' : 'gia_cliente_testo'),
            textAlign: TextAlign.center),
        actions: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(testi.t('gia_cliente_si'))),
            const SizedBox(height: 10),
            _bottoneBordo(() => Navigator.pop(c, false), testi.t('gia_cliente_no')),
          ]),
        ],
      ),
    );

/// Nota 478 V3: proposta di collegare Google o Apple. Ritorna 'google', 'apple' o null (no, grazie).
Future<String?> chiediCollegamento(BuildContext context, Testi testi, {required bool conApple}) =>
    showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(testi.t(conApple ? 'proposta_collega' : 'proposta_collega_google'), textAlign: TextAlign.center),
        actions: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ElevatedButton(onPressed: () => Navigator.pop(c, 'google'), child: Text(testi.t('collega_google'))),
            if (conApple) ...[
              const SizedBox(height: 10),
              ElevatedButton(onPressed: () => Navigator.pop(c, 'apple'), child: Text(testi.t('collega_apple'))),
            ],
            const SizedBox(height: 10),
            _bottoneBordo(() => Navigator.pop(c), testi.t('no_grazie')),
          ]),
        ],
      ),
    );

Widget _bottoneBordo(VoidCallback onPressed, String testo) => OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: Stile.verdeTesto,
        side: BorderSide(color: Stile.bordoVerde),
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        minimumSize: const Size.fromHeight(48),
      ),
      onPressed: onPressed,
      child: Text(testo),
    );
