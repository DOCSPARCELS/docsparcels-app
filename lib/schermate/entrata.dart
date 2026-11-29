import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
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
      await Api.entra(_login.text, _password.text, testi.lingua);
      try {
        await ArchivioChiave.salvaLogin(_login.text.trim());
      } catch (_) {}
      if (!mounted) return;
      await _proponiBiometria(testi);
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
      try {
        if (fornitore == 'apple') {
          await Api.entraApple(credenziali, testi.lingua);
        } else {
          await Api.entraGoogle(credenziali['id_token'] as String, testi.lingua);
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

  /// Pulsante Apple (nota 373 V43): quello ufficiale, nero nel tema chiaro e bianco nel tema scuro
  Widget _pulsanteApple(Testi testi) {
    final occupato = _attesa || _esterno != null;
    if (_esterno == 'apple') {
      return const SizedBox(
          height: 48, child: Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))));
    }
    return IgnorePointer(
      ignoring: occupato,
      child: SignInWithAppleButton(
        text: testi.t('accedi_apple'),
        height: 48,
        borderRadius: Stile.angoli,
        style: context.temaScuro ? SignInWithAppleButtonStyle.white : SignInWithAppleButtonStyle.black,
        onPressed: () => _entraConEsterno('apple'),
      ),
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
      ),
      onPressed: _attesa || _esterno != null ? null : () => _entraConEsterno('google'),
      child: _esterno == 'google'
          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset('assets/immagini/google_g.png', width: 20, height: 20),
              const SizedBox(width: 12),
              Flexible(
                child: Text(testi.t('accedi_google'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
              ),
            ]),
    );
  }

  /// Dopo la prima entrata: Face ID / impronta per le prossime aperture, se il telefono li ha.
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

  // Nota 434 V29: senza riquadro e senza titolo, solo i pulsanti
  Widget _riquadroAccesso(Testi testi) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _pulsanteGoogle(testi),
          // Nota 373 V43: Apple solo su iPhone
          if (AccessoApple.previsto) ...[const SizedBox(height: 10), _pulsanteApple(testi)],
          const SizedBox(height: 10),
          if (!_conEmail)
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => setState(() => _conEmail = true),
              child: Text(testi.t('accedi_email'), style: const TextStyle(fontWeight: FontWeight.w600)),
            )
          else ...[
            const SizedBox(height: 4),
            TextField(
              controller: _login,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              decoration: InputDecoration(labelText: testi.t('email')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _nascosta,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _attesa ? null : _entra(),
              decoration: InputDecoration(
                labelText: testi.t('password'),
                suffixIcon: IconButton(
                  icon: Icon(_nascosta ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _nascosta = !_nascosta),
                ),
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _attesa || _esterno != null ? null : _entra,
              child: _attesa
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(testi.t('entra')),
            ),
            // Nota 373 V37: stessa procedura della pagina del sito
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Stile.verdeTesto),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => SchermataRecuperoPassword(email: _login.text))),
              child: Text(testi.t('password_dimenticata')),
            ),
          ],
          if (_errore != null) ...[
            const SizedBox(height: 12),
            Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Stile.rosso)),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final testi = Testi.di(context);
    final larga = MediaQuery.of(context).size.width >= 700;
    final sinistra = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _riquadroTraccia(testi),
      const SizedBox(height: 10),
      _pulsanteGrande(Icons.calculate_outlined, testi.t('calcola_preventivo'), testi.t('preventivo_sotto'),
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SchermataPreventivo(pubblico: true)))),
      const SizedBox(height: 10),
      // Nota 434 V28: si spedisce e si paga con la carta senza account (dal preventivo pubblico)
      _pulsanteGrande(Icons.local_shipping_outlined, testi.t('spedisci_ora'), testi.t('spedisci_ora_sotto'),
          () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SchermataPreventivo(pubblico: true)))),
      const SizedBox(height: 10),
      // Nota 434 V29: blu come la barra in alto
      _pulsanteGrande(Icons.person_add_alt, testi.t('registrati'), testi.t('registrati_sotto'), () => _registrati(testi),
          colore: Stile.blu),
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
              if (larga)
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

/// Nota 434 V6 e V7: «Richiedi l'accesso» del sito, nella lingua dell'app, dentro l'app.
/// La usano la schermata di accesso e il preventivo senza account.
Future<void> apriRegistrazione(BuildContext context) async {
  final testi = Testi.di(context);
  final indirizzo = Uri.parse('${Config.indirizzo}/register').replace(queryParameters: {'lang': testi.lingua});
  try {
    if (await launchUrl(indirizzo, mode: LaunchMode.inAppBrowserView)) return;
  } catch (_) {}
  try {
    if (await launchUrl(indirizzo)) return;
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(testi.t('non_apribile'), textAlign: TextAlign.center)));
  }
}
