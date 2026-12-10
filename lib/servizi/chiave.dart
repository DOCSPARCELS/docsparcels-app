import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// La chiave personale dell'app, nel portachiavi del telefono
/// (Keychain su iPhone, Keystore su Android). Mai in chiaro.
class ArchivioChiave {
  static const _archivio = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _nome = 'chiave_app';

  static Future<String?> leggi() async {
    await _dopoInstallazione();
    return _archivio.read(key: _nome);
  }

  /// Nota 434 V6: su iPhone il portachiavi sopravvive alla disinstallazione, e reinstallando
  /// si rientrava senza password. I file dell'app invece spariscono: se il segno non c'e',
  /// e' un'installazione nuova e il portachiavi si svuota (si chiede di nuovo l'accesso).
  static bool _controllato = false;

  static Future<void> _dopoInstallazione() async {
    if (_controllato) return;
    _controllato = true;
    try {
      final segno = File('${(await getApplicationSupportDirectory()).path}/installata');
      if (await segno.exists()) return;
      await _archivio.deleteAll();
      await segno.create(recursive: true);
    } catch (_) {
      // se non si riesce a leggere o scrivere il segno, si resta come prima
    }
  }

  static Future<void> salva(String chiave) => _archivio.write(key: _nome, value: chiave);

  static Future<void> cancella() => _archivio.delete(key: _nome);

  /// Nota 510 V3: ruolo di chi e' entrato. Admin e operatori hanno la loro home e lo sblocco
  /// con Face ID o impronta obbligatorio a ogni apertura.
  static Future<String?> ruolo() => _archivio.read(key: 'ruolo_app');

  static Future<void> salvaRuolo(String ruolo) => _archivio.write(key: 'ruolo_app', value: ruolo);

  static Future<void> cancellaRuolo() => _archivio.delete(key: 'ruolo_app');

  static Future<bool> eStaff() async => const {'admin', 'operatore'}.contains(await ruolo());

  /// Nota 373 V11: l'ultima email (o nome utente) con cui si e' entrati, per riproporla
  /// all'accesso; resta anche dopo l'uscita.
  static Future<String?> ultimoLogin() => _archivio.read(key: 'ultimo_login');

  static Future<void> salvaLogin(String login) => _archivio.write(key: 'ultimo_login', value: login);

  /// Nota 373 V43: con cosa si e' entrati (password, google, apple): decide come si
  /// conferma l'eliminazione dell'account.
  static Future<String?> accessoCon() => _archivio.read(key: 'accesso_con');

  static Future<void> salvaAccessoCon(String come) => _archivio.write(key: 'accesso_con', value: come);

  /// Nota 478 V3: la proposta di collegare Google o Apple si fa una volta sola per ogni login.
  static Future<bool> propostaCollegamentoFatta(String login) async =>
      (await _archivio.read(key: 'proposta_collega_${login.trim().toLowerCase()}')) == '1';

  static Future<void> segnaPropostaCollegamento(String login) =>
      _archivio.write(key: 'proposta_collega_${login.trim().toLowerCase()}', value: '1');
}
