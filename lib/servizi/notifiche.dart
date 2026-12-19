import 'dart:io';

import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../admin/notifiche_staff.dart';
import '../schermate/dettaglio_spedizione.dart';
import '../schermate/le_mie_spedizioni.dart';
import 'api.dart';

/// Notifiche sul telefono con Firebase: permesso, codice del telefono registrato sul
/// gestionale (POST /app/api/dispositivo) e tolto all'uscita (DELETE).
/// Toccando una notifica di spedizione si apre il suo dettaglio (nota 368), anche ad app chiusa.
class Notifiche {
  static String? _codice;
  static String _lingua = 'it';
  static bool _ascolto = false;

  /// Navigatore dell'app, per aprire il dettaglio da una notifica
  static final navigatore = GlobalKey<NavigatorState>();

  /// Spedizione della notifica toccata, aperta appena il profilo e' pronto (dopo lo sblocco)
  static int? _daAprire;
  static bool _profiloPronto = false;

  /// Nota 510 V8: avviso allo staff di una richiesta da confermare: si apre «Da confermare»
  static const _urlDaConfermare = '/app/admin/da-confermare';
  static bool _apriDaConfermare = false;

  /// Nota 638: richiesta di un cliente senza spedizione (ritiro, ricarica): si apre la campanella
  static const _urlNotificheStaff = '/app/admin/notifiche';
  static bool _apriNotificheStaff = false;

  static bool _perNotificheStaff(RemoteMessage? messaggio) =>
      '${messaggio?.data['url'] ?? ''}'.startsWith(_urlNotificheStaff);

  /// Nota 638: chi e' entrato e' l'admin, con la campanella del gestionale (lo imposta HomeStaff)
  static bool campanellaAdmin = false;

  static bool _perDaConfermare(RemoteMessage? messaggio) =>
      '${messaggio?.data['url'] ?? ''}'.startsWith(_urlDaConfermare);

  /// All'avvio: la notifica che ha aperto l'app e quelle toccate con l'app in secondo piano.
  static Future<void> ascoltaTocchi() async {
    try {
      final iniziale = await FirebaseMessaging.instance.getInitialMessage();
      _daAprire = _spedizioneDi(iniziale) ?? _daAprire;
      _apriDaConfermare = _apriDaConfermare || _perDaConfermare(iniziale);
      _apriNotificheStaff = _apriNotificheStaff || _perNotificheStaff(iniziale);
      // una notifica arrivata con l'app aperta: la campanella si aggiorna (nota 392 V2)
      FirebaseMessaging.onMessage.listen((_) => aggiornaNumero());
      FirebaseMessaging.onMessageOpenedApp.listen((messaggio) {
        if (_perDaConfermare(messaggio)) {
          _apriDaConfermare = true;
          apriInAttesa();
          return;
        }
        if (_perNotificheStaff(messaggio)) {
          _apriNotificheStaff = true;
          apriInAttesa();
          return;
        }
        final id = _spedizioneDi(messaggio);
        if (id == null) return;
        _daAprire = id;
        apriInAttesa();
      });
    } catch (_) {
      // senza Firebase niente notifiche da aprire
    }
  }

  /// Non lette degli ultimi 30 giorni: campanella della home e numero sull'icona (nota 392 V2).
  static final nonLette = ValueNotifier<int>(0);

  /// Rilegge il numero dal gestionale e lo rimette sull'icona dell'app.
  static Future<void> aggiornaNumero() async {
    try {
      // Nota 638: per lo staff il numero e' quello della campanella del gestionale (solo admin)
      if (Api.staff) {
        if (campanellaAdmin) mostraNumero(await Api.adminNotificheNonLette());
        return;
      }
      final r = await Api.notifiche();
      mostraNumero((r['non_lette_recenti'] as num?)?.toInt() ?? 0);
    } catch (_) {
      // senza rete resta il numero di prima
    }
  }

  static void mostraNumero(int numero) {
    nonLette.value = numero;
    // su alcuni telefoni Android il numero non si puo' mostrare: si ignora
    AppBadgePlus.updateBadge(numero).catchError((_) {});
  }

  /// Segna lette (una, quelle di una spedizione o tutte) e aggiorna il numero.
  static Future<void> segnaLette({int? id, int? spedizioneId}) async {
    try {
      await Api.segnaNotificheLette(id: id, spedizioneId: spedizioneId);
    } catch (_) {}
    await aggiornaNumero();
  }

  /// Solo le notifiche che portano alla scheda di una spedizione (non eliminate o annullate).
  static int? _spedizioneDi(RemoteMessage? messaggio) {
    final dati = messaggio?.data ?? const {};
    final url = '${dati['url'] ?? ''}';
    // Nota 510 V10: allo staff il pagamento di un cliente apre quella spedizione
    if (!url.startsWith('/cliente/spedizione/') && !url.startsWith('/app/admin/spedizione/')) return null;
    return int.tryParse('${dati['spedizione_id'] ?? ''}');
  }

  /// Il profilo ha letto l'utente con la chiave valida: da qui si puo' aprire il dettaglio.
  static void profiloPronto() {
    _profiloPronto = true;
    apriInAttesa();
  }

  static void apriInAttesa() {
    final id = _daAprire;
    final nav = navigatore.currentState;
    if (_apriDaConfermare && nav != null && _profiloPronto && Api.staff) {
      _apriDaConfermare = false;
      nav.push(MaterialPageRoute(builder: (_) => const SchermataLeMieSpedizioni(modo: ModoElenco.daConfermare)));
      return;
    }
    if (_apriNotificheStaff && nav != null && _profiloPronto && Api.staff) {
      _apriNotificheStaff = false;
      if (campanellaAdmin) nav.push(MaterialPageRoute(builder: (_) => const SchermataNotificheStaff()));
      return;
    }
    if (id == null || nav == null || !_profiloPronto) return;
    _daAprire = null;
    nav.push(MaterialPageRoute(builder: (_) => SchermataDettaglioSpedizione(id: id)));
  }

  /// Nota 434 V6: telefono gia' registrato in questa apertura dell'app, con questa lingua
  static String? _registratoPer;

  /// Da chiamare con la chiave valida (dopo l'entrata o all'apertura del profilo).
  /// Nota 434 V6: una volta sola per apertura dell'app (di nuovo solo se cambia la lingua).
  static Future<void> attiva(String lingua) async {
    if (_registratoPer == lingua) return;
    _lingua = lingua;
    try {
      final messaggi = FirebaseMessaging.instance;
      final permesso = await messaggi.requestPermission(alert: true, badge: true, sound: true);
      final concesso = permesso.authorizationStatus == AuthorizationStatus.authorized ||
          permesso.authorizationStatus == AuthorizationStatus.provisional;
      final codice = await messaggi.getToken();
      if (codice == null) return;
      _codice = codice;
      // Nota 434 V21: col si'/no scelto dal cliente nel profilo
      await Api.registraTelefono(codice, Platform.isIOS ? 'ios' : 'android', lingua, concesso && await attiveSulTelefono());
      _registratoPer = lingua;
      if (!_ascolto) {
        _ascolto = true;
        // Firebase a volte cambia il codice: il gestionale va aggiornato
        messaggi.onTokenRefresh.listen((nuovo) async {
          _codice = nuovo;
          try {
            await Api.registraTelefono(nuovo, Platform.isIOS ? 'ios' : 'android', _lingua, await attiveSulTelefono());
          } catch (_) {}
        });
      }
    } catch (_) {
      // senza notifiche l'app funziona lo stesso
    }
  }

  /// All'uscita: il telefono non riceve piu' notifiche per questo account.
  static Future<void> disattiva() async {
    _profiloPronto = false;
    _registratoPer = null; // nota 434 V6: al prossimo accesso si registra di nuovo
    _daAprire = null;
    _apriDaConfermare = false;
    mostraNumero(0);
    final codice = _codice ?? await _codiceAttuale();
    if (codice == null) return;
    try {
      await Api.togliTelefono(codice);
    } catch (_) {}
    _codice = null;
  }

  // ------------------------------------------------------------ nota 434 V21: si'/no del cliente
  static const _archivio = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _nomeScelta = 'notifiche_attive';

  /// Notifiche sul telefono volute dal cliente (senza scelta: si')
  static Future<bool> attiveSulTelefono() async {
    try {
      return await _archivio.read(key: _nomeScelta) != 'no';
    } catch (_) {
      return true;
    }
  }

  /// Accende o spegne le notifiche di questo telefono sul gestionale. true se riuscito.
  static Future<bool> impostaAttive(bool attive, String lingua) async {
    try {
      final messaggi = FirebaseMessaging.instance;
      var concesso = true;
      if (attive) {
        final permesso = await messaggi.requestPermission(alert: true, badge: true, sound: true);
        concesso = permesso.authorizationStatus == AuthorizationStatus.authorized ||
            permesso.authorizationStatus == AuthorizationStatus.provisional;
      }
      final codice = _codice ?? await messaggi.getToken();
      if (codice == null) return false;
      _codice = codice;
      await Api.registraTelefono(codice, Platform.isIOS ? 'ios' : 'android', lingua, attive && concesso);
      await _archivio.write(key: _nomeScelta, value: attive ? 'si' : 'no');
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _codiceAttuale() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }
}
