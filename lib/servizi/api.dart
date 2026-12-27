import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import 'biometria.dart';
import 'chiave.dart';
import 'google.dart';
import 'notifiche.dart';

/// Errore del gestionale: [codice] e' quello che manda il server (es. credenziali_errate),
/// l'app lo traduce con Testi.errore().
/// Nota 623: toglie dal testo del server tag HTML, stili ed entita' (es. il messaggio della
/// generazione con «span style display margin-bottom 8px…»); i <br>, <p>, <li> diventano a capo.
String testoPulito(String testo) {
  var s = testo
      .replaceAll(RegExp(r'<(style|script)[^>]*>[\s\S]*?</\1>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<\s*(br|/p|/div|/li|/h\d)\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<\s*li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const entita = {'&nbsp;': ' ', '&amp;': '&', '&lt;': '<', '&gt;': '>', '&quot;': '"', '&#39;': "'", '&apos;': "'",
      '&egrave;': 'è', '&eacute;': 'é', '&agrave;': 'à', '&ograve;': 'ò', '&ugrave;': 'ù', '&igrave;': 'ì'};
  entita.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.tryParse(m[1]!) ?? 32));
  return s
      .split('\n')
      .map((r) => r.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
      .where((r) => r.isNotEmpty)
      .join('\n');
}

class ErroreApi implements Exception {
  ErroreApi(this.codice, [this.stato, this.messaggio, this.corpo]);

  final String codice;
  final int? stato;

  /// Testo dell'errore scritto dal server (gia' nella lingua del cliente), se c'e'
  final String? messaggio;

  /// Risposta completa del server, per i casi da gestire a parte (es. prezzo_aggiornato)
  final Map<String, dynamic>? corpo;

  @override
  String toString() => 'ErroreApi($codice, $stato)';
}

/// Chiamate al gestionale. La chiave va nell'intestazione X-App-Chiave
/// (sul server Apache toglie «Authorization»).
class Api {
  static const _tempo = Duration(seconds: 20);

  /// Nota 510 V9: admin o operatore. Le schermate sono quelle dei clienti; con [staff] le stesse
  /// chiamate vanno agli indirizzi dello staff (/app/api/admin/...), che rispondono nella stessa
  /// forma. Lo accende la home dello staff, lo spegne l'uscita.
  static bool staff = false;

  /// Nota 510 V8/V9: staff in Nuova spedizione o Preventivo per conto di un cliente (codice):
  /// le chiamate dell'area cliente vanno a /app/api/admin/per-cliente/<codice>/...
  static String? perCliente;
  static String? nomePerCliente;

  /// Nota 623: aperta dalla scheda del contatto: 'a' = «Spedisci a» (destinatario), 'da' = «Ricevi da»
  /// (mittente); null = la riga «Società» di sempre
  static String? versoPerCliente;

  static Uri _url(String percorso) {
    if (staff && perCliente != null && percorso.startsWith('/cliente/api/')) {
      percorso = '/app/api/admin/per-cliente/${Uri.encodeComponent(perCliente!)}/${percorso.substring(9)}';
    }
    return Uri.parse('${Config.indirizzo}$percorso');
  }

  static Future<Map<String, String>> _intestazioni({bool conChiave = true}) async {
    final intestazioni = {'Content-Type': 'application/json', 'Accept': 'application/json'};
    if (conChiave) {
      intestazioni['X-App-Chiave'] = await ArchivioChiave.leggi() ?? '';
    }
    return intestazioni;
  }

  /// Corpo intero della risposta; se il server dice errore lancia ErroreApi.
  static Map<String, dynamic> _corpo(http.Response r) {
    Map<String, dynamic> corpo = {};
    try {
      corpo = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ErroreApi(r.statusCode == 401 ? 'chiave_non_valida' : 'generico', r.statusCode);
    }
    if (r.statusCode >= 400 || corpo['success'] != true) {
      final codice = (corpo['codice'] as String?) ??
          (corpo['documenti_oltre_peso'] == true ? 'documenti_oltre_peso' : null) ??
          (r.statusCode == 401 ? 'chiave_non_valida' : r.statusCode == 429 ? 'troppe_richieste' : 'generico');
      final testo = corpo['error'];
      // Nota 623: il messaggio del server sempre pulito, senza HTML/CSS
      throw ErroreApi(codice, r.statusCode, testo is String && testo.trim().isNotEmpty ? testoPulito(testo) : null, corpo);
    }
    return corpo;
  }

  static Map<String, dynamic> _risposta(http.Response r) =>
      (_corpo(r)['data'] as Map<String, dynamic>?) ?? {};

  static Future<http.Response> _manda(Future<http.Response> Function() chiamata, {Duration tempo = _tempo}) async {
    try {
      return await chiamata().timeout(tempo);
    } on SocketException {
      throw ErroreApi('rete');
    } on HttpException {
      throw ErroreApi('rete');
    } on Exception catch (e) {
      if (e.toString().contains('TimeoutException')) throw ErroreApi('rete');
      rethrow;
    }
  }

  /// POST /app/api/entra: salva la chiave e ritorna i dati dell'utente.
  static Future<Map<String, dynamic>> entra(String login, String password, String lingua) async {
    final r = await _manda(() async => http.post(
          _url('/app/api/entra'),
          headers: await _intestazioni(conChiave: false),
          body: jsonEncode({
            'login': login.trim(),
            'password': password,
            'lingua': lingua,
            'telefono': Platform.isIOS ? 'iPhone' : 'Android',
            'piattaforma': Platform.isIOS ? 'ios' : 'android',
            'versione': Config.versione,
            // Nota 510 V3: questa app sa gestire anche admin e operatori
            'area_staff': true,
          }),
        ));
    final dati = _risposta(r);
    await ArchivioChiave.salva(dati['chiave'] as String);
    await ArchivioChiave.salvaAccessoCon('password');
    final utente = (dati['utente'] as Map<String, dynamic>?) ?? {};
    await ArchivioChiave.salvaRuolo('${utente['ruolo'] ?? ''}');
    return utente;
  }

  /// POST /app/api/entra-google (nota 373 V41): entrata con il gettone di Google.
  /// Se l'account Google non e' ancora di un cliente: ErroreApi con codice «da_collegare».
  /// Nota 478 V3: email di nessun cliente = codice «gia_cliente»; [nuovo] = «No, sono nuovo».
  static Future<Map<String, dynamic>> entraGoogle(String gettone, String lingua, {bool nuovo = false}) =>
      _entraEsterno('/app/api/entra-google', {'id_token': gettone, 'lingua': lingua, if (nuovo) 'nuovo': true});

  /// POST /app/api/entra-apple (nota 373 V43, solo iPhone): gettone, codice e nome di Apple.
  static Future<Map<String, dynamic>> entraApple(Map<String, dynamic> credenziali, String lingua,
          {bool nuovo = false}) =>
      _entraEsterno('/app/api/entra-apple', {...credenziali, 'lingua': lingua, if (nuovo) 'nuovo': true});

  /// Nota 478 V3: POST /app/api/collega-esterno, gia' entrati: collega Google o Apple per le volte dopo.
  static Future<void> collegaEsterno(String fornitore, Map<String, dynamic> credenziali) async {
    _risposta(await _manda(() async => http.post(
          _url('/app/api/collega-esterno'),
          headers: await _intestazioni(),
          body: jsonEncode({...credenziali, 'fornitore': fornitore}),
        )));
  }

  /// POST /app/api/collega-<fornitore> (google o apple): collega l'account con email e password, ed entra.
  static Future<Map<String, dynamic>> collega(
          String fornitore, Map<String, dynamic> credenziali, String login, String password, String lingua) =>
      _entraEsterno('/app/api/collega-$fornitore',
          {...credenziali, 'login': login.trim(), 'password': password, 'lingua': lingua});

  static Future<Map<String, dynamic>> _entraEsterno(String percorso, Map<String, dynamic> corpo) async {
    final r = await _manda(() async => http.post(
          _url(percorso),
          headers: await _intestazioni(conChiave: false),
          body: jsonEncode({
            ...corpo,
            // Nota 638 V2: come entra(), admin e operatori entrano anche con Google e Apple
            'area_staff': true,
            'telefono': Platform.isIOS ? 'iPhone' : 'Android',
            'piattaforma': Platform.isIOS ? 'ios' : 'android',
            'versione': Config.versione,
          }),
        ));
    final dati = _risposta(r);
    await ArchivioChiave.salva(dati['chiave'] as String);
    await ArchivioChiave.salvaAccessoCon(percorso.contains('apple') ? 'apple' : 'google');
    final utente = (dati['utente'] as Map<String, dynamic>?) ?? {};
    await ArchivioChiave.salvaRuolo('${utente['ruolo'] ?? ''}');
    return utente;
  }

  /// POST /app/api/password-dimenticata (nota 373 V37): il link per una password nuova.
  /// Il server risponde allo stesso modo che l'email esista o no.
  static Future<void> passwordDimenticata(String email, String lingua) async {
    _risposta(await _manda(() async => http.post(
          _url('/app/api/password-dimenticata'),
          headers: await _intestazioni(conChiave: false),
          body: jsonEncode({'email': email.trim(), 'lingua': lingua}),
        )));
  }

  /// GET /app/api/io: chi e' collegato.
  static Future<Map<String, dynamic>> io() async =>
      _risposta(await _manda(() async => http.get(_url('/app/api/io'), headers: await _intestazioni())));

  /// GET /cliente/api/credito: saldo del credito prepagato ({'attivo': false} se non c'e').
  /// Nota 434 V6: [soloSaldo] per la home, senza scaricare i movimenti.
  static Future<Map<String, dynamic>> credito({bool soloSaldo = false}) async => _risposta(await _manda(() async =>
      http.get(_url(soloSaldo ? '/cliente/api/credito?solo_saldo=1' : '/cliente/api/credito'),
          headers: await _intestazioni())));

  /// GET /api/nazioni/elenco: tutte le nazioni con codice, nome, alias e se il CAP e' obbligatorio.
  /// Nota 434 V7: [pubblico] senza la chiave dell'app (preventivo senza accesso)
  static Future<List<Map<String, dynamic>>> nazioni({bool pubblico = false}) async {
    final corpo = _corpo(await _manda(() async =>
        http.get(_url('/api/nazioni/elenco'), headers: await _intestazioni(conChiave: !pubblico))));
    return ((corpo['data'] as List?) ?? []).cast<Map<String, dynamic>>();
  }

  /// GET /api/nazioni/ue: codici delle nazioni UE (fuori UE con un pacco serve la dogana) e territori
  /// che si riconoscono dal CAP ({'ES': {'35': 'IC'}}: le Canarie sono fuori UE, nota 373 V22).
  /// Nota 436 V5: anche i festivi (AAAA-MM-GG), dalla lista unica del server.
  static Future<({Set<String> codici, Map<String, dynamic> territori, Set<String> festivi})> nazioniUe(
      {bool pubblico = false}) async {
    final corpo = _corpo(await _manda(() async =>
        http.get(_url('/api/nazioni/ue'), headers: await _intestazioni(conChiave: !pubblico))));
    final dati = (corpo['data'] as Map?) ?? {};
    return (
      codici: ((dati['codici'] as List?) ?? []).map((c) => '$c'.toUpperCase()).toSet(),
      territori: ((dati['territori_da_cap'] as Map?) ?? {}).cast<String, dynamic>(),
      festivi: ((dati['festivi'] as List?) ?? []).map((g) => '$g').toSet(),
    );
  }

  /// Nota 468: CAP e citta' corrispondono? Regola del gestionale (GET /api/nazioni/cap-citta, solo Italia).
  /// true anche se il server non risponde: il calcolo e la generazione lo ricontrollano comunque.
  static Future<bool> capCittaOk(String citta, String cap, String nazione) async {
    try {
      final corpo = _corpo(await _manda(() async => http.get(
            _url('/api/nazioni/cap-citta?citta=${Uri.encodeQueryComponent(citta)}'
                '&cap=${Uri.encodeQueryComponent(cap)}&nazione=${Uri.encodeQueryComponent(nazione)}'),
            headers: await _intestazioni(conChiave: false),
          )));
      return ((corpo['data'] as Map?) ?? {})['ok'] != false;
    } catch (_) {
      return true;
    }
  }

  /// Nota 486 V10: consegna al punto, i telefoni che devono essere cellulari e non lo sono.
  /// Regola del gestionale (GET /api/nazioni/cellulari). Ogni voce: {ruolo, sezione ('mitt'/'dest'), bordo, avviso},
  /// testi gia' nella lingua dell'app. Lista vuota anche se il server non risponde: la generazione lo ricontrolla.
  /// Nota 486 V13: in coda anche i cellulari di 9 cifre, con 'solo_avviso': true (avvertenza che non blocca).
  static Future<List<Map<String, dynamic>>> cellulariMancanti({
    required dynamic servizioId,
    required String mittTelefono,
    required String mittNazione,
    required String destTelefono,
    required String destNazione,
    required String lingua,
  }) async {
    try {
      final q = {
        'servizio_id': '${servizioId ?? ''}',
        'mitt_telefono': mittTelefono,
        'mitt_nazione': mittNazione,
        'dest_telefono': destTelefono,
        'dest_nazione': destNazione,
        'lingua': lingua,
      }.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
      final corpo = _corpo(await _manda(() async => http.get(
            _url('/api/nazioni/cellulari?$q'),
            headers: await _intestazioni(conChiave: false),
          )));
      final dati = (corpo['data'] as Map?) ?? {};
      final lista = (dati['mancanti'] as List?) ?? [];
      final avvertenze = (dati['avvertenze'] as List?) ?? [];
      // Nota 488: testi dei pulsanti «Si', e' questo» / «No, correggo» nella lingua dell'app
      final pulsanti = ((dati['pulsanti_nove_cifre'] as Map?) ?? {}).cast<String, dynamic>();
      return [
        ...lista.whereType<Map>().map((m) => m.cast<String, dynamic>()),
        ...avvertenze.whereType<Map>().map((m) => {
              ...m.cast<String, dynamic>(),
              'solo_avviso': true,
              'si': pulsanti['si'],
              'no': pulsanti['no'],
            }),
      ];
    } catch (_) {
      return [];
    }
  }

  /// true se la destinazione e' fuori dall'UE, con la regola del gestionale (nazioni_service.codice_fiscale):
  /// nazione fuori elenco, oppure territorio fuori UE indicato dal CAP.
  static bool fuoriUe(String nazione, String cap, Set<String> codici, Map<String, dynamic> territori) {
    var codice = nazione.trim().toUpperCase();
    if (codice.isEmpty || codici.isEmpty) return false;
    final prefissi = territori[codice];
    final cifre = cap.replaceAll(RegExp(r'\D'), '');
    if (prefissi is Map && cifre.length == 5 && prefissi[cifre.substring(0, 2)] != null) {
      codice = '${prefissi[cifre.substring(0, 2)]}';
    }
    return !codici.contains(codice);
  }

  /// Nota 373 V22: a video il numero della fattura e' senza anno (399/2026 -> 399). Il numero vero non cambia.
  static String numeroFattura(dynamic numero) => '${numero ?? ''}'.replaceFirst(RegExp(r'/\d{4}$'), '');

  /// Nota 434 V7: POST /api/preventivo-pubblico, senza accesso: il listino pubblico del sito.
  /// Le tariffe hanno gli stessi campi di [calcola] (nome, colore, totale), gia' in ordine.
  static Future<List<Map<String, dynamic>>> preventivoPubblico(Map<String, dynamic> dati) async {
    final corpo = _corpo(await _manda(() async => http.post(
          _url('/api/preventivo-pubblico'),
          headers: await _intestazioni(conChiave: false),
          body: jsonEncode(dati),
        ), tempo: const Duration(seconds: 60)));
    final d = (corpo['data'] as Map?) ?? {};
    final ivaInclusa = d['imponibile'] == true;
    final servizi = ((d['servizi'] as List?) ?? [])
        .cast<Map<String, dynamic>>()
        .map((s) => {...s, 'iva_inclusa': ivaInclusa})
        .toList();
    servizi.sort((a, b) => ((a['totale'] as num?) ?? 0).compareTo((b['totale'] as num?) ?? 0));
    return servizi;
  }

  /// Nota 434 V29: senza account, imballaggi di default dei clienti e motivi di esportazione della dogana.
  static Future<Map<String, dynamic>> datiPubblici() async => _risposta(await _manda(
      () async => http.get(_url('/app/api/imballaggi-pubblici'), headers: await _intestazioni(conChiave: false))));

  /// Nota 434 V29: immagini dello slider della home del sito, lette dal server (senza accesso).
  static Future<List<String>> immaginiIngresso() async {
    final d = _risposta(await _manda(
        () async => http.get(_url('/app/api/immagini-ingresso'), headers: await _intestazioni(conChiave: false))));
    return ((d['immagini'] as List?) ?? []).map((u) => '$u').where((u) => u.startsWith('https://')).toList();
  }

  /// Nota 434 V28: spedizione senza account. La stessa «Richiedi spedizione» del sito
  /// (POST /api/richiesta-spedizione) col blocco 'ospite_app'. Ritorna {riferimento, pagamento: {url}}.
  static Future<Map<String, dynamic>> richiestaOspite(Map<String, dynamic> dati, String lingua) async =>
      _risposta(await _manda(
          () async => http.post(
                _url('/api/richiesta-spedizione').replace(queryParameters: {'lang': lingua}),
                headers: await _intestazioni(conChiave: false),
                body: jsonEncode(dati),
              ),
          tempo: const Duration(seconds: 60)));

  /// Nota 434 V30: registrazione fatta nell'app (la stessa del sito sul server). Ritorna il testo per il cliente.
  static Future<String> registrati(Map<String, dynamic> dati) async =>
      '${(_risposta(await _manda(() async => http.post(
                _url('/app/api/registrazione'),
                headers: await _intestazioni(conChiave: false),
                body: jsonEncode(dati),
              ))))['messaggio'] ?? ''}';

  /// Nota 434 V28: primo accesso con Google o Apple, dati mancanti. Ritorna il testo per il cliente.
  static Future<String> completaRegistrazione(Map<String, dynamic> dati) async =>
      '${(_risposta(await _manda(() async => http.post(
                _url('/app/api/completa-registrazione'),
                headers: await _intestazioni(conChiave: false),
                body: jsonEncode(dati),
              ))))['messaggio'] ?? ''}';

  /// Nota 434 V7: GET /api/traccia-pubblica, senza accesso: stato e passaggi da AWB o MOS,
  /// senza dati personali (solo CAP, citta' e nazione). Il server limita le ricerche.
  static Future<Map<String, dynamic>> tracciaPubblica(String numero, String lingua) async => _risposta(
      await _manda(() async => http.get(
          _url('/api/traccia-pubblica').replace(queryParameters: {'numero': numero, 'lang': lingua}),
          headers: await _intestazioni(conChiave: false)), tempo: const Duration(seconds: 40)));

  /// POST /cliente/api/calcola: le tariffe che il cliente vede nell'area cliente, gia' in ordine
  /// dalla piu' economica. Il calcolo lo fa tutto il server (listini, sconti, carburante, IVA).
  static Future<List<Map<String, dynamic>>> calcola(Map<String, dynamic> dati) async {
    final corpo = _corpo(await _manda(() async => http.post(
          _url('/cliente/api/calcola'),
          headers: await _intestazioni(),
          body: jsonEncode(dati),
        ), tempo: const Duration(seconds: 90)));  // i corrieri esterni a volte rispondono piano
    final servizi = ((corpo['servizi'] as List?) ?? []).cast<Map<String, dynamic>>();
    servizi.sort((a, b) => ((a['totale'] as num?) ?? 0).compareTo((b['totale'] as num?) ?? 0));
    return servizi;
  }

  // ------------------------------------------------------------ nuova spedizione (nota 367)

  static Future<Map<String, dynamic>> _getCorpo(String percorso) async =>
      _corpo(await _manda(() async => http.get(_url(percorso), headers: await _intestazioni())));

  static Future<Map<String, dynamic>> _postCorpo(String percorso, Map<String, dynamic> dati,
          {Duration tempo = _tempo}) async =>
      _corpo(await _manda(() async => http.post(_url(percorso), headers: await _intestazioni(), body: jsonEncode(dati)),
          tempo: tempo));

  // ------------------------------------------------------------ assistenza remota (nota 538 V2)

  /// Niente, codice da dettare (in_attesa) o sessione attiva: come sul sito.
  static Future<Map<String, dynamic>> assistenzaStato() async =>
      (await _getCorpo('/cliente/api/assistenza/stato'))['data'] as Map<String, dynamic>? ?? {};

  /// «Richiedi assistenza»: torna lo stato con il codice da dettare.
  static Future<Map<String, dynamic>> assistenzaRichiedi() async =>
      (await _postCorpo('/cliente/api/assistenza/richiedi', {}))['data'] as Map<String, dynamic>? ?? {};

  /// Biglietto e indirizzo del collegamento continuo (scripts/assistenza_collegamento.py).
  static Future<Map<String, dynamic>> assistenzaBiglietto() async =>
      (await _getCorpo('/cliente/api/assistenza/biglietto'))['data'] as Map<String, dynamic>? ?? {};

  /// Chiude la sessione o rifiuta la richiesta.
  static Future<void> assistenzaChiudi() async => _postCorpo('/cliente/api/assistenza/chiudi', {});

  // ------------------------------------------------------------ email alla generazione (nota 545)

  /// {disponibile, notif_<tipo>_<canale>...}: le stesse caselle del sito e della scheda contatto (nota 567 V3).
  static Future<Map<String, dynamic>> preferenzeEmail() async =>
      (await _getCorpo('/cliente/api/preferenze-email'))['data'] as Map<String, dynamic>? ?? {};

  /// Nota 567 V3: una casella della tabellina delle notifiche per volta (notif_<tipo>_<canale>).
  static Future<Map<String, dynamic>> salvaPreferenzaCliente(String chiave, bool acceso) async =>
      (await _postCorpo('/cliente/api/preferenze-email', {chiave: acceso}))['data'] as Map<String, dynamic>? ?? {};

  // ------------------------------------------------------------ notifiche (nota 392 V2)

  /// Ultime notifiche del cliente e quante non lette degli ultimi 30 giorni (non_lette_recenti).
  /// Nota 550: con [pagina] 50 alla volta, con {pagina, pagine, totale}.
  static Future<Map<String, dynamic>> notifiche({int? pagina}) async =>
      _getCorpo('/cliente/api/notifiche${pagina == null ? '' : '?page=$pagina'}');

  /// Segna lette una notifica ([id]), quelle di una spedizione ([spedizioneId]) o tutte (nessuno dei due).
  static Future<void> segnaNotificheLette({int? id, int? spedizioneId}) async {
    await _postCorpo('/cliente/api/notifiche/segna_lette',
        {if (id != null) 'id': id, if (spedizioneId != null) 'spedizione_id': spedizioneId});
  }

  /// Mittente dall'anagrafica, tipologie, imballaggi, assicurazione, prima data valida.
  static Future<Map<String, dynamic>> datiNuovaSpedizione() async =>
      ((await _getCorpo('/cliente/api/nuova_spedizione/dati'))['data'] as Map<String, dynamic>?) ?? {};

  /// Rubrica e indirizzi gia' usati del cliente. Il server risponde con una lista semplice.
  static Future<List<Map<String, dynamic>>> rubrica() async {
    final r = await _manda(() async => http.get(_url('/cliente/api/autocomplete_contatti?q=*&storico=1'),
        headers: await _intestazioni()));
    if (r.statusCode == 401) throw ErroreApi('chiave_non_valida', 401);
    if (r.statusCode >= 400) throw ErroreApi('generico', r.statusCode);
    try {
      return ((jsonDecode(utf8.decode(r.bodyBytes)) as List?) ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      throw ErroreApi('generico', r.statusCode);
    }
  }

  /// Nota 373 V23: i ritiri del cliente, come la pagina «Ritiri» del sito. {ritiri, pagina, pagine}
  static Future<Map<String, dynamic>> ritiri({int pagina = 1}) async =>
      ((await _getCorpo('/cliente/api/ritiri?page=$pagina'))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 373 V30: scheda di un ritiro del cliente, con colli e note (senza le righe interne).
  static Future<Map<String, dynamic>> ritiro(int id) async =>
      ((await _getCorpo('/cliente/api/ritiri/$id'))['data'] as Map<String, dynamic>?) ?? {};

  /// Salva in rubrica un mittente o destinatario scritto a mano.
  /// Nota 373 V18: ritiro chiesto dal cliente (come «Nuovo ritiro» del sito). Ritorna {messaggio, ritiro_id}.
  static Future<Map<String, dynamic>> prenotaRitiro(Map<String, dynamic> dati) async =>
      _postCorpo('/cliente/api/ritiri', dati, tempo: const Duration(seconds: 60));

  /// Nota 645 (staff): i ritiri della sezione Ritiri del gestionale. [quando]: oggi, domani,
  /// da_prenotare, tutti. {ritiri, pagina, pagine, totale, puo_prenotare, vettori}
  static Future<Map<String, dynamic>> ritiriStaff(String quando, {int pagina = 1}) async =>
      ((await _getCorpo('/app/api/admin/ritiri?quando=$quando&page=$pagina'))['data'] as Map<String, dynamic>?) ?? {};

  static Future<Map<String, dynamic>> ritiroStaff(int id) async =>
      ((await _getCorpo('/app/api/admin/ritiri/$id'))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 645 (staff): nuovo ritiro «Da prenotare». Ritorna {ritiro, messaggio}
  static Future<Map<String, dynamic>> nuovoRitiroStaff(Map<String, dynamic> dati) async =>
      ((await _postCorpo('/app/api/admin/ritiri', dati, tempo: const Duration(seconds: 60)))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 645 (staff): «Prenota ritiro» del gestionale; il corriere puo' metterci un po'.
  /// Ritorna {ritiro, prenotazione, messaggio}
  static Future<Map<String, dynamic>> prenotaRitiroStaff(int id) async =>
      ((await _postCorpo('/app/api/admin/ritiri/$id/prenota', {}, tempo: const Duration(seconds: 120)))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Nota 641 (staff): un messaggio all'Assistente, o il Sì / No alla card. [dati]: conversazione, turno,
  /// testo, allegati, azione, conferma. Ritorna {conversazione, turno, testo, scheda, chiedi, errore}.
  /// L'Assistente puo' lavorare anche un paio di minuti.
  static Future<Map<String, dynamic>> assistente(Map<String, dynamic> dati) async =>
      ((await _postCorpo('/app/api/admin/assistente', dati, tempo: const Duration(seconds: 180)))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Nota 668: la risposta letta con la voce naturale di Google (mp3 in base64), o null: allora legge il telefono.
  static Future<String?> assistenteVoce(String testo) async {
    final r = await _postCorpo('/app/api/admin/assistente/voce', {'testo': testo}, tempo: const Duration(seconds: 8));
    return (r['data'] as Map<String, dynamic>?)?['audio'] as String?;
  }

  /// Nota 641: la risposta di un messaggio gia' mandato, se la connessione e' caduta ({in_corso: true} se lavora ancora)
  static Future<Map<String, dynamic>> assistenteRisposta(int conversazione, String turno) async =>
      ((await _getCorpo('/app/api/admin/assistente/$conversazione/$turno'))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 648: pop-up «Ritiro da prenotare» della home: spedizione, giorni, orari e testi dal server.
  /// null se non c'e' niente da prenotare.
  static Future<Map<String, dynamic>?> ritiroMancante() async =>
      (await _getCorpo('/cliente/api/ritiro_mancante'))['data'] as Map<String, dynamic>?;

  /// Nota 648 V2: il pop-up e' comparso, torna dalle 17 o il giorno dopo
  static Future<void> ritiroMancanteVisto(int spedizioneId) async =>
      _postCorpo('/cliente/api/ritiro_mancante/$spedizioneId/visto', {});

  /// Nota 648: il ritiro della singola spedizione, col suo corriere. Stessa rotta del sito. {prenotato, messaggio}
  static Future<Map<String, dynamic>> prenotaRitiroSpedizione(int spedizioneId, Map<String, dynamic> dati) async =>
      _postCorpo('/cliente/api/spedizioni/$spedizioneId/prenota_ritiro', dati, tempo: const Duration(seconds: 120));

  /// Nota 434 V26: Si' all'avviso UPS dopo l'invio. Stessa rotta del sito (prenota_ritiro con
  /// conferma_ups): il server prenota coi dati del ritiro gia' salvati sulla spedizione.
  static Future<Map<String, dynamic>> confermaRitiroUps(int spedizioneId) async =>
      _postCorpo('/cliente/api/spedizioni/$spedizioneId/prenota_ritiro', {'conferma_ups': true},
          tempo: const Duration(seconds: 60));

  static Future<void> salvaInRubrica(Map<String, dynamic> contatto) async {
    await _postCorpo('/cliente/api/contatti/aggiungi-da-spedizione', contatto);
  }

  /// Punti dei servizi Point vicino al mittente o al destinatario, con la differenza di prezzo.
  /// Nota 434 V21: POST /cliente/api/punti_vicini, punti del corriere del servizio vicino al mittente.
  /// Nota 434 V22: {punti, corriere_non_deciso} (servizio con piu' corrieri: nessun punto)
  static Future<Map<String, dynamic>> puntiVicini(Map<String, dynamic> dati) =>
      _postCorpo('/cliente/api/punti_vicini', dati, tempo: const Duration(seconds: 40));

  /// Nota 434 V22: GET /cliente/api/indirizzi/suggerimenti, suggerimenti di Google nella nazione scelta
  /// [pubblico]: senza account (registrazione nell'app, nota 434 V30), stessa funzione del server
  static Future<List<Map<String, dynamic>>> suggerimentiIndirizzo(
      String testo, String nazione, String lingua, String sessione,
      {bool pubblico = false, bool localita = false, String? citta, String? cap}) async {
    // Nota 510 V19: tipo=localita per i campi CAP e Citta' (zone postali e localita', come il gestionale)
    // Nota 530: con la citta' gia' scritta solo le vie di quella citta'
    // Nota 550: campo Citta' col CAP gia' scritto: solo le citta' di quel CAP
    final tipo = {
      if (localita) 'tipo': 'localita',
      if (!localita && (citta ?? '').isNotEmpty) 'citta': citta!,
      if (localita && (cap ?? '').isNotEmpty) 'cap': cap!,
    };
    if (pubblico) {
      final r = _corpo(await _manda(() async => http.get(
          _url('/app/api/indirizzi/suggerimenti').replace(
              queryParameters: {'q': testo, 'nazione': nazione, 'lingua': lingua, 'sessione': sessione, ...tipo}),
          headers: await _intestazioni(conChiave: false))));
      return ((r['suggerimenti'] as List?) ?? []).cast<Map<String, dynamic>>();
    }
    final corpo = await _getCorpo(Uri(path: '/cliente/api/indirizzi/suggerimenti', queryParameters: {
      'q': testo,
      'nazione': nazione,
      'lingua': lingua,
      'sessione': sessione,
      ...tipo,
    }).toString());
    return ((corpo['suggerimenti'] as List?) ?? []).cast<Map<String, dynamic>>();
  }

  /// Nota 550: CAP e citta' d'accordo? (GET /api/nazioni/cap-citta, la regola unica del gestionale).
  /// Il messaggio da mostrare se non lo sono, null se vanno bene o non si possono controllare.
  static Future<String?> capCittaSbagliati(String citta, String cap, String nazione, {bool pubblico = false}) async =>
      (await capCittaEsito(citta, cap, nazione, pubblico: pubblico)).errore;

  /// Nota 725 V3: errore (CAP di un'altra provincia, blocca) e avviso (CAP che non esiste per una
  /// citta' con piu' CAP, non blocca) del controllo del gestionale. Senza risposta: niente.
  /// Nota 725 V5: il server ora blocca anche il CAP che non esiste (ok false, tipo 'non_trovato'):
  /// [nonTrovato] dice che l'errore e' quello, per mostrarlo nella lingua dell'app.
  static Future<({String? errore, bool avviso, bool nonTrovato})> capCittaEsito(String citta, String cap, String nazione,
      {bool pubblico = false}) async {
    if (citta.trim().isEmpty || cap.trim().isEmpty) return (errore: null, avviso: false, nonTrovato: false);
    try {
      final q = Uri(queryParameters: {'citta': citta.trim(), 'cap': cap.trim(), 'nazione': nazione}).query;
      final corpo = _corpo(await _manda(() async =>
          http.get(_url('/api/nazioni/cap-citta?$q'), headers: await _intestazioni(conChiave: !pubblico))));
      final d = (corpo['data'] as Map?) ?? {};
      if (d['ok'] == false) {
        return (errore: '${d['messaggio'] ?? ''}', avviso: false, nonTrovato: d['tipo'] == 'non_trovato');
      }
      return (errore: null, avviso: '${d['avviso'] ?? ''}'.isNotEmpty, nonTrovato: false);
    } catch (_) {
      // senza risposta non si blocca: il controllo resta sul server
      return (errore: null, avviso: false, nonTrovato: false);
    }
  }

  /// Nota 434 V22: GET /cliente/api/indirizzi/dettaglio, via e civico, CAP, citta', provincia e nazione
  static Future<Map<String, dynamic>?> dettaglioIndirizzo(String id, String lingua, String sessione,
      {bool pubblico = false, bool localita = false}) async {
    final tipo = localita ? {'tipo': 'localita'} : const <String, String>{};
    if (pubblico) {
      final r = _corpo(await _manda(() async => http.get(
          _url('/app/api/indirizzi/dettaglio')
              .replace(queryParameters: {'id': id, 'lingua': lingua, 'sessione': sessione, ...tipo}),
          headers: await _intestazioni(conChiave: false))));
      return (r['data'] as Map?)?.cast<String, dynamic>();
    }
    final corpo = await _getCorpo(Uri(path: '/cliente/api/indirizzi/dettaglio', queryParameters: {
      'id': id,
      'lingua': lingua,
      'sessione': sessione,
      ...tipo,
    }).toString());
    return (corpo['data'] as Map?)?.cast<String, dynamic>();
  }

  static Future<List<Map<String, dynamic>>> puntiServizio(Map<String, dynamic> dati) async {
    final corpo = await _postCorpo('/cliente/api/punti_servizio', dati, tempo: const Duration(seconds: 40));
    return ((corpo['punti'] as List?) ?? []).cast<Map<String, dynamic>>();
  }

  /// Nota 462 V2: punti Poste di un CAP italiano per chi spedisce senza account, gli stessi del
  /// modulo del sito (GET /api/sda/delivery-points/all, senza chiave)
  static Future<List<Map<String, dynamic>>> puntiPubblici(String cap) async {
    final corpo = _corpo(await _manda(() async => http.get(
          _url('/api/sda/delivery-points/all?cap=${Uri.encodeQueryComponent(cap)}'),
          headers: await _intestazioni(conChiave: false),
        ), tempo: const Duration(seconds: 40)));
    return ((corpo['delivery_points'] as List?) ?? []).cast<Map<String, dynamic>>();
  }

  /// Crea o aggiorna la bozza: {spedizione_id, mos, prezzo}. Il prezzo lo rifa' il server.
  static Future<Map<String, dynamic>> salvaBozza(Map<String, dynamic> dati) async =>
      _postCorpo('/cliente/api/salva_bozza_spedizione', dati, tempo: const Duration(seconds: 90));

  static Future<Map<String, dynamic>> datiBozza(int id) async =>
      ((await _getCorpo('/cliente/api/bozze/$id/dati'))['data'] as Map<String, dynamic>?) ?? {};

  /// Come paga il cliente: {prepagato, residuo, sufficiente, rimessa, totale, banca}.
  static Future<Map<String, dynamic>> opzioniPagamento(int bozzaId) async =>
      ((await _getCorpo('/cliente/api/opzioni_pagamento/$bozzaId'))['data'] as Map<String, dynamic>?) ?? {};

  /// Invia la richiesta: {nuova_id, pagamento?, ...}.
  static Future<Map<String, dynamic>> inviaSpedizione(int bozzaId, String? metodo,
          {num ricaricoFornitore = 0, num? costoPiuEconomico, num? costoFornitore}) async =>
      _postCorpo('/cliente/api/invia_spedizione', {
        'spedizione_id': bozzaId,
        if (metodo != null) 'metodo_pagamento': metodo,
        // Nota 623: i due costi (card piu' economica e card scelta) per la regola 621 V2 del server;
        // prima non si mandavano e il fornitore scelto dallo staff restava al prezzo del piu' economico
        if (costoPiuEconomico != null && costoFornitore != null) ...{
          'costo_piu_economico': costoPiuEconomico,
          'costo_fornitore': costoFornitore,
        },
        // Nota 530 V2 (staff): differenza lorda del fornitore scelto nel preventivo; il server la
        // scorpora e la salva come il clic sulla card del gestionale (solo prezzi, niente generazione)
        if (ricaricoFornitore > 0) 'ricarico_fornitore': ricaricoFornitore,
      },
          tempo: const Duration(seconds: 120));

  static Future<void> eliminaBozza(int bozzaId) async {
    await _postCorpo('/cliente/api/elimina_bozze', {'ids': [bozzaId]});
  }

  /// Nota 406: spedizione non generata e non inviata («da completare»), come il cestino del sito.
  static Future<void> eliminaDaCompletare(int id) async {
    await _postCorpo('/cliente/api/elimina_bozze_da_completare', {'ids': [id]});
  }

  /// Nota 617 V3 (staff): modifica di un contatto del gestionale (solo i campi cambiati)
  static Future<void> aggiornaContattoStaff(int id, Map<String, dynamic> campi) async {
    _corpo(await _manda(() async => http.patch(_url('/app/api/admin/contatto/$id'),
        headers: await _intestazioni(), body: jsonEncode(campi))));
  }

  /// Nota 617 V3 (staff): il Calcola del form della spedizione (card salvate, niente generato)
  static Future<Map<String, dynamic>> calcolaFornitoriStaff(int id) =>
      _postCorpo('/app/api/admin/spedizione/$id/calcola-fornitori', {}, tempo: const Duration(seconds: 90));

  /// Nota 617 V3 (staff): solo il fornitore scelto (PATCH set-fornitore del gestionale), senza generare
  static Future<void> salvaFornitoreStaff(int id, Map<String, dynamic> card) async {
    _corpo(await _manda(() async => http.patch(_url('/api/spedizioni/$id/set-fornitore'),
        headers: await _intestazioni(),
        body: jsonEncode({
          'fornitore': card['corriere'],
          'fornitore_service_code': card['fornitore_service_code'],
          'quotazione_id': card['quotazione_id'],
          'tariffa_base': card['tariffa_vendita'],
          'servizio': card['servizio_interno'],
        }))));
  }

  /// Nota 617 V3 (staff): salva il preventivo per conto del cliente (o dell'occasionale)
  static Future<Map<String, dynamic>> salvaPreventivo(Map<String, dynamic> dati) =>
      _postCorpo('/cliente/api/salva_preventivo', dati);

  /// Nota 623 (staff): elenco dei preventivi, dal piu' nuovo, con ricerca e periodo
  static Future<Map<String, dynamic>> preventiviStaff(
      {String cerca = '', int pagina = 1, String? dataDa, String? dataA}) async {
    final q = Uri(queryParameters: {
      'search': cerca,
      'page': '$pagina',
      'page_size': '25',
      if (dataDa != null) 'data_da': dataDa,
      if (dataA != null) 'data_a': dataA,
    }).query;
    return ((await _getCorpo('/app/api/admin/preventivi?$q'))['data'] as Map<String, dynamic>?) ?? {};
  }

  /// Nota 623 (staff): un preventivo da riaprire (luoghi, contatti, colli, servizio, cliente)
  static Future<Map<String, dynamic>> preventivoStaff(int id) async =>
      ((await _getCorpo('/app/api/admin/preventivo/$id'))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 623 (staff): mittente, destinatario e colli di un'incompleta, campo per campo
  /// Nota 632: [richiesta] = la richiesta dal sito ancora da confermare (stessi campi)
  static Future<Map<String, dynamic>> datiIncompletaStaff(int id, {bool richiesta = false}) async =>
      ((await _getCorpo(richiesta ? '/app/api/admin/richiesta/$id/dati' : '/app/api/admin/spedizione/$id/dati'))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Nota 623 (staff): salva le correzioni dell'incompleta; ritorna {ricalcola}. Un dato sbagliato
  /// = ErroreApi col campo da correggere in corpo['campo'] (es. dest_provincia)
  static Future<Map<String, dynamic>> salvaDatiIncompletaStaff(int id, Map<String, dynamic> dati,
      {bool richiesta = false}) async {
    return _risposta(await _manda(() async => http.patch(
        _url(richiesta ? '/app/api/admin/richiesta/$id/dati' : '/app/api/admin/spedizione/$id/dati'),
        headers: await _intestazioni(),
        body: jsonEncode(dati))));
  }

  /// Nota 632 (staff): conferma la richiesta dal sito (come Conferma del gestionale): nasce la
  /// spedizione da completare. Ritorna il suo numero (MOS).
  static Future<int?> confermaRichiestaStaff(int rid) async {
    final r = await _postCorpo('/app/api/admin/richiesta/$rid/conferma', {});
    final dati = r['data'] is Map ? r['data'] as Map : r;
    return int.tryParse('${dati['spedizione_id'] ?? ''}');
  }

  /// Nota 623 (staff): spedizione GENERATA eliminata col cestino del gestionale (stesso indirizzo
  /// delle incomplete: SpedizioneDeleteService annulla anche presso il corriere, se lo fa il gestionale)
  static Future<void> eliminaGenerataStaff(int id) async {
    await _postCorpo('/api/spedizioni/$id/delete', {});
  }

  /// Nota 617 V3 (staff): Incompleta eliminata come dalla lista del gestionale
  /// (POST /api/spedizioni/<id>/delete, col permesso «elimina spedizioni»).
  static Future<void> eliminaIncompletaStaff(int id) async {
    await _postCorpo('/api/spedizioni/$id/delete', {});
  }

  /// Nota 617 V3 (staff): bozza salvata dall'app eliminata col pulsante Elimina del gestionale
  /// (POST /api/bozza_cliente/<mos>/elimina, nota 555).
  static Future<void> eliminaBozzaStaff(int mos) async {
    await _postCorpo('/api/bozza_cliente/$mos/elimina', {});
  }

  /// Nota 406: spedizione generata, l'eliminazione la fa l'assistenza. Ritorna il messaggio del server.
  static Future<String?> richiediEliminazione(int id) async =>
      (await _postCorpo('/cliente/api/richiedi_eliminazione/$id', {}))['messaggio'] as String?;

  /// Pagamento con carta non completato: la spedizione torna bozza.
  static Future<void> annullaPagamento(int spedizioneId) async {
    await _postCorpo('/cliente/api/annulla_pagamento_spedizione/$spedizioneId', {});
  }

  // ------------------------------------------------------------ le mie spedizioni (nota 368)

  /// Elenco come nel sito: stato '' (tutte), 'transito', 'consegnate', 'bozze'.
  /// {spedizioni: [...], pagina, pagine, totale}
  static Future<Map<String, dynamic>> leMieSpedizioni(
      {String stato = '', String cerca = '', int pagina = 1, String? dataDa, String? dataA,
      Map<String, String> filtriStaff = const {}, bool daConfermare = false}) async {
    if (staff) {
      // Nota 510 V8: stessi filtri della ricerca spedizioni del gestionale; Da confermare tutto insieme
      if (daConfermare) {
        return ((await _getCorpo('/app/api/admin/da-confermare'))['data'] as Map<String, dynamic>?) ?? {};
      }
      final q = Uri(queryParameters: {
        'search': cerca,
        'page': '$pagina',
        'page_size': '25',
        if (dataDa != null) 'data_da': dataDa,
        if (dataA != null) 'data_a': dataA,
        ...filtriStaff,
      }).query;
      return ((await _getCorpo('/app/api/admin/spedizioni?$q'))['data'] as Map<String, dynamic>?) ?? {};
    }
    final parametri = Uri(queryParameters: {
      'stato': stato,
      'search': cerca,
      'page': '$pagina',
      'page_size': '25',
      // nota 434: periodo da giorno a giorno (YYYY-MM-DD), insieme alla ricerca
      if (dataDa != null) 'data_da': dataDa,
      if (dataA != null) 'data_a': dataA,
    }).query;
    return ((await _getCorpo('/cliente/api/le_mie_spedizioni?$parametri'))['data'] as Map<String, dynamic>?) ?? {};
  }

  /// Riepilogo della spedizione (stato, servizio, colli, mittente, destinatario, totale).
  /// [vecchia] = spedizione del gestionale precedente.
  static Future<Map<String, dynamic>> spedizione(int id, {bool vecchia = false, bool richiesta = false}) async =>
      ((await _getCorpo(staff
              // Nota 510 V9: la stessa scheda per lo staff, di qualsiasi spedizione (o richiesta dal modulo)
              ? (richiesta
                  ? '/app/api/admin/richiesta/$id'
                  : vecchia
                      ? '/app/api/admin/anteprima-vecchia/$id'
                      : '/app/api/admin/anteprima/$id')
              : vecchia
                  ? '/cliente/api/anteprima-vecchia/$id'
                  : '/cliente/api/anteprima/$id'))['data'] as Map<String, dynamic>?) ??
      {};

  /// Passaggi del tracciamento, dal piu' recente: {data, ora, testo, luogo}.
  /// Il server li manda in due forme (dai corrieri o dalla cache): qui diventano una sola.
  static Future<List<Map<String, String>>> tracciamento(int id) async {
    final corpo = await _getCorpo('/api/tracking/tracking/spedizioni/$id/events');
    String testo(dynamic v) => v == null ? '' : '$v'.trim();
    return [
      for (final e in ((corpo['events'] as List?) ?? []).cast<Map<String, dynamic>>())
        {
          'data': dataBreve(testo(e['data'] ?? e['date'])),
          'ora': testo(e['ora'] ?? e['time']),
          'testo': frase(testo(e['commento_personalizzato']).isNotEmpty
              ? testo(e['commento_personalizzato'])
              : testo(e['commento'] ?? e['description'])),
          'luogo': nomeProprio(testo(e['location']).isNotEmpty ? testo(e['location']) : testo(e['city'])),
        }
    ];
  }

  /// AAAA-MM-GG (o GG/MM/AAAA) -> gg.mm.aa; il resto com'e'.
  static String dataBreve(String v) {
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(v);
    if (iso != null) return '${iso[3]}.${iso[2]}.${iso[1]!.substring(2)}';
    final barre = RegExp(r'^(\d{2})/(\d{2})/(\d{2,4})$').firstMatch(v);
    if (barre != null) return '${barre[1]}.${barre[2]}.${barre[3]!.substring(barre[3]!.length - 2)}';
    return v;
  }

  static bool _stampatello(String v) => v.contains(RegExp(r'[A-Z]')) && v == v.toUpperCase();

  /// Testo dei corrieri in stampatello: solo la prima lettera maiuscola.
  static String frase(String v) {
    if (!_stampatello(v)) return v;
    final minuscolo = v.toLowerCase();
    return minuscolo.isEmpty ? v : minuscolo[0].toUpperCase() + minuscolo.substring(1);
  }

  static const _piccole = {'di', 'de', 'del', 'della', 'dei', 'da', 'il', 'lo', 'la', 'e', 'o'};

  /// Luoghi in stampatello: maiuscola a ogni parola, sigle fra parentesi e nazioni di due lettere intatte.
  static String nomeProprio(String v) {
    if (!_stampatello(v)) return v;
    var primo = true;
    return v.split(' ').map((p) {
      final parola = p;
      final e = primo;
      primo = false;
      if (RegExp(r'^\(?[A-Z]{2}\)?,?$').hasMatch(parola) && !e) return parola;
      final m = parola.toLowerCase();
      if (!e && _piccole.contains(m)) return m;
      return m.split('-').map((x) => x.isEmpty ? x : x[0].toUpperCase() + x.substring(1)).join('-');
    }).join(' ');
  }

  /// Nota 373 V23: «CAP città provincia nazione». Il CAP una volta sola, anche quando nella scheda
  /// e' scritto pure dentro la citta' (es. cap 00185, citta' «Roma 00185»).
  static String rigaLuogo(dynamic cap, dynamic citta, [dynamic provincia, dynamic nazione]) {
    String testo(dynamic v) => v == null ? '' : '$v'.trim();
    final codice = testo(cap);
    var luogo = testo(citta);
    if (codice.contains(RegExp(r'\d'))) {
      luogo = luogo
          .split(RegExp(r'\s+'))
          .where((p) => p.replaceAll(RegExp(r'^[(,]+|[),]+$'), '') != codice)
          .join(' ');
    }
    return [codice, nomeProprio(luogo), testo(provincia).toUpperCase(), nomeProprio(testo(nazione))]
        .where((v) => v.isNotEmpty)
        .join(' ');
  }

  /// Documenti scaricabili: [{tipo: awb|proforma|allegato|dogana|reso, nome, url}].
  static Future<List<Map<String, String>>> documenti(int id) async {
    final d = ((await _getCorpo('/api/spedizioni/$id/documenti'))['documenti'] as Map<String, dynamic>?) ?? {};
    final voci = <Map<String, String>>[];
    if (d['awb_url'] != null) voci.add({'tipo': 'awb', 'nome': '', 'url': '${d['awb_url']}'});
    if (d['proforma_url'] != null) voci.add({'tipo': 'proforma', 'nome': '', 'url': '${d['proforma_url']}'});
    for (final a in ((d['ddt_allegati'] as List?) ?? []).cast<Map<String, dynamic>>()) {
      voci.add({'tipo': 'allegato', 'nome': '${a['nome_originale'] ?? ''}', 'url': '${a['url']}'});
    }
    for (final a in ((d['documenti_doganali_manuali'] as List?) ?? []).cast<Map<String, dynamic>>()) {
      voci.add({'tipo': 'dogana', 'nome': '${a['nome'] ?? a['tipo'] ?? ''}', 'url': '${a['url']}'});
    }
    if (d['reverse_qr_url'] != null) voci.add({'tipo': 'reso', 'nome': '', 'url': '${d['reverse_qr_url']}'});
    return voci;
  }

  /// Chi paga manda l'etichetta al mittente (nota 368 V3). canale 'email': {messaggio};
  /// canale 'whatsapp': {testo, link, whatsapp} con il link firmato all'etichetta (7 giorni).
  static Future<Map<String, dynamic>> etichettaAlMittente(int id, String canale, {String? email, String? telefono}) async =>
      ((await _postCorpo('/cliente/api/spedizione/$id/etichetta_al_mittente',
              {'canale': canale, if (email != null) 'email': email, if (telefono != null) 'telefono': telefono},
              tempo: const Duration(seconds: 60)))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Scarica un documento con la chiave dell'app (i PDF non si aprono senza).
  static Future<List<int>> scarica(String percorsoOUrl) async {
    final r = await _manda(() async => http.get(Uri.parse(indirizzo(percorsoOUrl)), headers: await _intestazioni()),
        tempo: const Duration(seconds: 60));
    if (r.statusCode == 401) throw ErroreApi('chiave_non_valida', 401);
    if (r.statusCode >= 400 || r.bodyBytes.isEmpty) throw ErroreApi('documento_non_disponibile', r.statusCode);
    return r.bodyBytes;
  }

  // ------------------------------------------------------------ pagamenti e fatture (nota 369)

  /// {spedizioni: [{id, data, destinatario, dest_citta, servizio, importo, scadenza_link, pagamento}],
  ///  fatture: {quante, totale, scadute}}
  static Future<Map<String, dynamic>> pagamentiAperti() async =>
      ((await _getCorpo('/cliente/api/pagamenti_aperti'))['data'] as Map<String, dynamic>?) ?? {};

  /// stato: '' (tutte), 'da_pagare', 'pagate'. {fatture, pagina, pagine, totale_fatture}
  /// Nota 510 V8: per lo staff le fatture di tutti i clienti, [cerca] nel cliente o nel numero.
  static Future<Map<String, dynamic>> fatture({String stato = '', int pagina = 1, int perPagina = 25, String cerca = ''}) async {
    if (staff) {
      final q = Uri(queryParameters: {'stato': stato, 'page': '$pagina', 'per_pagina': '$perPagina', 'q': cerca}).query;
      return ((await _getCorpo('/app/api/admin/fatture?$q'))['data'] as Map<String, dynamic>?) ?? {};
    }
    final q = Uri(queryParameters: {'stato': stato, 'pagina': '$pagina', 'per_pagina': '$perPagina'}).query;
    return ((await _getCorpo('/cliente/api/fatture?$q'))['data'] as Map<String, dynamic>?) ?? {};
  }

  /// Fattura con le righe.
  static Future<Map<String, dynamic>> fattura(int id) async =>
      ((await _getCorpo(staff ? '/app/api/admin/fattura/$id' : '/cliente/api/fatture/$id'))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Nota 510 V13: card dei fornitori per il preventivo dello staff, lo stesso indirizzo del form
  /// del preventivo del gestionale (chiede i prezzi ai corrieri; senza preventivo_id non salva).
  static Future<Map<String, dynamic>> fornitoriPreventivoStaff(Map<String, dynamic> dati) async =>
      _postCorpo('/api/preventivo/tariffe_corriere', dati, tempo: const Duration(seconds: 90));

  /// Nota 510 V14: «Richiesta di pagamento» del gestionale (popup-richiesta-pagamento.js), stessi
  /// indirizzi e stessi campi: myPOS e Fabrick mandano il link della carta, Intesa e Mediobanca gli
  /// estremi del bonifico, per email (parte subito) o WhatsApp (il messaggio lo manda lo staff).
  static Future<Map<String, dynamic>> richiestaPagamentoGestionale(String fornitore, Map<String, dynamic> corpo) async {
    final percorso = fornitore == 'mypos'
        ? '/api/mypos/richieste/crea'
        : (fornitore == 'intesa' || fornitore == 'mediobanca')
            ? '/api/bonifico/richieste/crea'
            : '/api/fabrick/richieste/crea';
    return _postCorpo(percorso, {'provider': fornitore, ...corpo}, tempo: const Duration(seconds: 60));
  }

  /// Nota 510 V14: messaggio WhatsApp di una richiesta di pagamento (come consegnaAWhatsApp del gestionale)
  static Future<Map<String, dynamic>> whatsappRichiestaPagamento(String fornitore, int id, String telefono) async =>
      _getCorpo('/api/wallet_pagamenti/$fornitore/$id/whatsapp?telefono=${Uri.encodeComponent(telefono)}');

  /// Nota 510 V16: data e modalita' di pagamento (i due campi del form della spedizione), con
  /// l'elenco delle modalita' del gestionale. Solo per le spedizioni senza codice cliente.
  static Future<Map<String, dynamic>> pagamentoSpedizioneStaff(int id) async =>
      ((await _getCorpo('/app/api/admin/spedizione/$id/pagamento'))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 510 V16: registra il pagamento ricevuto (contanti, carta, bancomat...), come il form
  static Future<Map<String, dynamic>> registraPagamentoStaff(int id, String data, String modalita) async =>
      _postCorpo('/app/api/admin/spedizione/$id/pagamento', {'data_pagamento': data, 'modalita_pagamento': modalita});

  /// Nota 510 V26: registra il pagamento ricevuto di una fattura con l'indirizzo del gestionale
  /// (stessa funzione del pulsante pagamento della fattura: stato, spedizioni e richieste allineati)
  static Future<Map<String, dynamic>> registraPagamentoFattura(int id, String data, String modalita) async =>
      _postCorpo('/api/fatture/$id/pagamento', {'data_pagamento': data, 'modalita_pagamento': modalita});

  /// Nota 510 V10: come puo' essere pagata una spedizione non generata (popup di Genera del gestionale)
  static Future<Map<String, dynamic>> opzioniPagamentoStaff(int id) async =>
      ((await _getCorpo('/api/spedizione/$id/opzioni-pagamento'))['data'] as Map<String, dynamic>?) ?? {};

  /// Nota 510 V10: manda al cliente la richiesta di pagamento (carta o bonifico), la stessa del
  /// gestionale: il collegamento arriva all'email del cliente.
  static Future<Map<String, dynamic>> richiediPagamentoStaff(int id, String metodo) async =>
      _postCorpo('/api/spedizione/$id/richiedi-pagamento', {'metodo': metodo}, tempo: const Duration(seconds: 60));

  /// Nota 510 V8, Invia fattura per email (staff): la manda davvero, come il gestionale.
  static Future<Map<String, dynamic>> inviaFatturaEmail(int id, String email) async =>
      _postCorpo('/api/fatture/invia_email', {'fatture': [id], 'emails': [email]}, tempo: const Duration(seconds: 60));

  /// Nota 510 V8, Invia fattura su WhatsApp (staff): il gestionale non manda niente, prepara
  /// l'indirizzo wa.me col messaggio e il link al PDF; si apre WhatsApp e si preme invio li'.
  static Future<Map<String, dynamic>> whatsappFattura(int id) async =>
      ((await _postCorpo('/api/fatture/$id/whatsapp', {}))['data'] as Map<String, dynamic>?) ?? {};

  /// Paga una o piu' fatture: metodo 'credito' | 'carta' | 'bonifico'.
  /// Risposta: {metodo, importo, causale, url (carta), banca (bonifico)}.
  static Future<Map<String, dynamic>> pagaFatture(List<int> ids, String metodo) async =>
      _postCorpo('/cliente/api/paga_fatture', {'ids': ids, 'metodo': metodo}, tempo: const Duration(seconds: 60));

  /// Paga una spedizione in attesa di pagamento: metodo 'carta' | 'bonifico'.
  static Future<Map<String, dynamic>> pagaSpedizione(int id, String metodo) async =>
      _postCorpo('/cliente/api/paga_spedizione/$id', {'metodo': metodo}, tempo: const Duration(seconds: 60));

  /// Richiesta di ricarica del credito (minimo € 10): metodo 'carta' | 'bonifico'.
  static Future<Map<String, dynamic>> richiediRicarica(double importo, String metodo) async =>
      _postCorpo('/cliente/api/richiedi_ricarica', {'importo': importo, 'metodo': metodo},
          tempo: const Duration(seconds: 60));

  /// Soglia sotto la quale il gestionale avvisa che il credito sta finendo.
  static Future<void> salvaSoglia(double soglia) async {
    await _postCorpo('/cliente/api/soglia_credito', {'soglia': soglia});
  }

  // ------------------------------------------------------------ profilo (nota 372)

  /// {nome, cognome, email, nome_utente, codice, registrato_il, ultimo_accesso, societa, foto}
  static Future<Map<String, dynamic>> mioAccount() async =>
      ((await _getCorpo('/cliente/api/mio_account'))['data'] as Map<String, dynamic>?) ?? {};

  static Future<Map<String, dynamic>> salvaAccount(String nome, String cognome, String email) async =>
      ((await _postCorpo('/profile/dati', {'nome': nome, 'cognome': cognome, 'email': email}))['data']
          as Map<String, dynamic>?) ??
      {};

  static Future<void> cambiaPassword(String attuale, String nuova, String conferma) async {
    await _postCorpo('/profile/password', {'attuale': attuale, 'nuova': nuova, 'conferma': conferma});
  }

  /// Foto del profilo (JPG, PNG o WebP, massimo 5 MB): il server la ritaglia quadrata.
  static Future<String?> caricaFoto(List<int> byte, String nomeFile) async {
    final richiesta = http.MultipartRequest('POST', _url('/profile/avatar'))
      ..headers['X-App-Chiave'] = await ArchivioChiave.leggi() ?? ''
      ..headers['Accept'] = 'application/json'
      ..files.add(http.MultipartFile.fromBytes('immagine', byte, filename: nomeFile));
    final r = await _manda(() async => http.Response.fromStream(await richiesta.send()),
        tempo: const Duration(seconds: 60));
    return (_risposta(r)['url'] as String?);
  }

  static Future<void> togliFoto() async {
    _corpo(await _manda(() async => http.delete(_url('/profile/avatar'), headers: await _intestazioni())));
  }

  /// Intestazioni per leggere la foto del profilo (serve la chiave).
  static Future<Map<String, String>> intestazioniImmagine() async =>
      {'X-App-Chiave': await ArchivioChiave.leggi() ?? ''};

  /// {id, modificabili: {...}, solo_lettura: {...}, condizioni: {...}}
  static Future<Map<String, dynamic>> miaScheda() async =>
      ((await _getCorpo('/cliente/api/mia_scheda'))['data'] as Map<String, dynamic>?) ?? {};

  /// Salva campi di un contatto della rubrica o della propria scheda (solo quelli cambiati).
  static Future<void> aggiornaContatto(int id, Map<String, dynamic> campi) async {
    await _postCorpo('/cliente/api/contatti/$id/aggiorna', campi);
  }

  /// Nuovo contatto in rubrica: {contatto_id, codice}.
  static Future<Map<String, dynamic>> nuovoContatto(Map<String, dynamic> campi) async =>
      _postCorpo('/cliente/api/contatti/salva', campi);

  static Future<void> eliminaContatto(int id) async {
    await _postCorpo('/cliente/api/contatti/$id/elimina', {});
  }

  /// Lingua dei testi del server e delle notifiche (it, en, es, fr, de).
  static Future<void> cambiaLingua(String lingua) async {
    await _postCorpo('/app/api/lingua', {'lingua': lingua});
  }

  /// Elimina l'account (serve la password). L'account viene disattivato subito.
  static Future<void> eliminaAccount(String password) async {
    await _postCorpo('/app/api/elimina_account', {'password': password});
  }

  /// Nota 373 V43: chi e' entrato con Apple o Google conferma l'eliminazione con loro.
  /// Per Apple il gestionale revoca anche l'accesso presso Apple.
  static Future<void> eliminaAccountConferma(String fornitore, Map<String, dynamic> credenziali) async {
    await _postCorpo('/app/api/elimina_account', {...credenziali, 'fornitore': fornitore});
  }

  /// Indirizzo completo di una pagina del gestionale (pagamento myPOS).
  static String indirizzo(String percorsoOUrl) =>
      percorsoOUrl.startsWith('http') ? percorsoOUrl : '${Config.indirizzo}$percorsoOUrl';

  /// POST /app/api/dispositivo: il telefono riceve le notifiche di questo account.
  static Future<void> registraTelefono(String codice, String piattaforma, String lingua, bool attive) async {
    _risposta(await _manda(() async => http.post(
          _url('/app/api/dispositivo'),
          headers: await _intestazioni(),
          body: jsonEncode({
            'codice_notifica': codice,
            'piattaforma': piattaforma,
            'lingua': lingua,
            'versione': Config.versione,
            'notifiche_attive': attive,
          }),
        )));
  }

  /// DELETE /app/api/dispositivo: il telefono non riceve piu' notifiche.
  static Future<void> togliTelefono(String codice) async {
    _risposta(await _manda(() async => http.delete(
          _url('/app/api/dispositivo'),
          headers: await _intestazioni(),
          body: jsonEncode({'codice_notifica': codice}),
        )));
  }

  /// POST /app/api/esci: la chiave smette di valere; si cancella comunque dal telefono.
  // ------------------------------------------------------------ nota 510 V3: admin e operatori

  /// Nota 638: GET /app/api/admin/notifiche: la campanella dell'admin, le stesse notifiche del gestionale:
  /// {notifiche, non_lette, gruppi, pagina, pagine, totale}. [gruppo]: una sola campanella.
  static Future<Map<String, dynamic>> adminNotifiche({int pagina = 1, String? gruppo}) async =>
      ((await _getCorpo('/app/api/admin/notifiche?page=$pagina${gruppo == null ? '' : '&gruppo=$gruppo'}'))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Nota 638: solo quante non lette, per il numero sulla campanella.
  static Future<int> adminNotificheNonLette() async =>
      (((await _getCorpo('/app/api/admin/notifiche?solo_numero=1'))['data'] as Map?)?['non_lette'] as num?)?.toInt() ?? 0;

  /// Nota 638: segna letta una notifica ([tipo] e [spedizioneId]) o tutte ([gruppo] = solo quelle).
  static Future<void> adminNotificheLette({String? tipo, int? spedizioneId, String? gruppo}) async {
    await _postCorpo('/app/api/admin/notifiche/lette', {
      if (tipo != null) 'tipo': tipo,
      if (spedizioneId != null) 'spedizione_id': spedizioneId,
      if (gruppo != null) 'gruppo': gruppo,
    });
  }

  /// GET /app/api/admin/permessi: ruolo, permessi del menu del gestionale e card della home.
  static Future<Map<String, dynamic>> adminPermessi() async =>
      _risposta(await _manda(() async => http.get(_url('/app/api/admin/permessi'), headers: await _intestazioni())));

  /// GET /app/api/admin/da-confermare/conteggio: richieste dal modulo + Incomplete.
  static Future<Map<String, dynamic>> adminDaConfermare() async => _risposta(await _manda(
      () async => http.get(_url('/app/api/admin/da-confermare/conteggio'), headers: await _intestazioni())));

  /// GET /api/trova_spedizione (la lente del gestionale): MOS, AWB, telefono, società.
  /// Risposta intera: spedizione_id + db_source (una sola), spedizioni (elenco) o bozza_cliente.
  /// Nessun risultato = ErroreApi con stato 404.
  static Future<Map<String, dynamic>> trova(String testo) async => _corpo(await _manda(() async => http.get(
      _url('/api/trova_spedizione?q=${Uri.encodeQueryComponent(testo.trim())}'),
      headers: await _intestazioni())));

  /// GET /app/api/admin/spedizioni/filtri: voci delle tendine (vettori, termini di pagamento).
  static Future<Map<String, dynamic>> filtriSpedizioniStaff() async =>
      ((await _getCorpo('/app/api/admin/spedizioni/filtri'))['data'] as Map<String, dynamic>?) ?? {};

  /// GET /api/indirizzi/suggerimenti: clienti per il filtro Cliente (come nel gestionale).
  static Future<List<Map<String, dynamic>>> suggerimentiClienti(String testo) async {
    final corpo = await _getCorpoLibero('/api/indirizzi/suggerimenti?q=${Uri.encodeQueryComponent(testo)}');
    final elenco = corpo['risultati'] ?? corpo['suggerimenti'] ?? corpo['data'] ?? corpo['items'];
    return elenco is List ? elenco.cast<Map<String, dynamic>>() : [];
  }

  /// GET /api/spedizione/quotazioni_fornitori/<id>: card dei fornitori salvate (come nel gestionale).
  /// Nota 530: i servizi del cliente della spedizione col totale di vendita del box (staff)
  static Future<List<Map<String, dynamic>>> serviziSpedizioneStaff(int id) async =>
      (((await _getCorpo('/app/api/admin/spedizione/$id/servizi'))['data'] as List?) ?? [])
          .cast<Map<String, dynamic>>();

  static Future<Map<String, dynamic>> quotazioniFornitori(int id) async =>
      _corpo(await _manda(() async =>
          http.get(_url('/api/spedizione/quotazioni_fornitori/$id'), headers: await _intestazioni())));

  /// Nota 656: POST /app/api/admin/bozza/<id>/incompleta: salvata dallo staff, diventa una
  /// spedizione incompleta del gestionale con la stessa MOS. Non genera niente.
  static Future<void> incompletaDaBozzaStaff(int bozzaId) async {
    await _postCorpo('/app/api/admin/bozza/$bozzaId/incompleta', {});
  }

  /// Nota 530 V2: POST /app/api/admin/bozza/<id>/fornitore: il fornitore scelto nel preventivo
  /// si salva nella bozza (null = lo toglie). Non genera niente.
  static Future<void> fornitoreBozzaStaff(int bozzaId, Map<String, dynamic>? card) async {
    await _postCorpo('/app/api/admin/bozza/$bozzaId/fornitore', {
      'fornitore': card?['corriere'],
      'fornitore_service_code': card?['fornitore_service_code'],
    });
  }

  /// Nota 510 V8: Conferma dalle card dei fornitori, con le stesse chiamate del gestionale:
  /// PATCH /api/spedizioni/<id>/set-fornitore (fornitore, servizio e vendita della card), poi
  /// POST /api/genera-spedizione-fornitore. ATTENZIONE: genera la spedizione vera col corriere.
  /// Nota 510 V27: toglie il punto salvato della spedizione, come la X del form del gestionale
  /// (POST /api/delivery-point/remove; ruolo 'destinazione' o 'mittente')
  static Future<Map<String, dynamic>> togliPunto(int spedizioneId, String ruolo) =>
      _postCorpo('/api/delivery-point/remove', {'spedizione_id': spedizioneId, 'ruolo': ruolo});

  static Future<Map<String, dynamic>> confermaFornitore(int id, String servizioId, Map<String, dynamic> card) async {
    _corpo(await _manda(() async => http.patch(_url('/api/spedizioni/$id/set-fornitore'),
        headers: await _intestazioni(),
        body: jsonEncode({
          'fornitore': card['corriere'],
          'fornitore_service_code': card['fornitore_service_code'],
          'quotazione_id': card['quotazione_id'],
          'tariffa_base': card['tariffa_vendita'],
          'servizio': card['servizio_interno'],
        }))));
    return _corpo(await _manda(
        () async => http.post(_url('/api/genera-spedizione-fornitore'),
            headers: await _intestazioni(),
            body: jsonEncode({
              'spedizione_id': id,
              'corriere': card['corriere'],
              'servizio_fornitore': card['servizio'],
              'servizio_id': int.tryParse(servizioId),
              'fornitore_service_code': card['fornitore_service_code'],
              'quotazione_id': card['quotazione_id'],
              'packaging_note': card['packaging_note'],
              'prezzo': card['prezzo'],
              'label_format': 'pdf_a4',
              // Nota 258: il server ricontrolla la vendita salvata prima di generare
              'controllo_vendita': true,
              'tariffa_vendita_attesa': card['tariffa_vendita'],
            })),
        tempo: const Duration(seconds: 120)));
  }

  /// Nota 510 V8: contatti dello staff (tutti), con la ricerca: {contatti, pagina, pagine, totale}.
  static Future<Map<String, dynamic>> contattiStaff(String testo, {int pagina = 1}) async =>
      ((await _getCorpo('/app/api/admin/contatti?${Uri(queryParameters: {'q': testo, 'page': '$pagina'}).query}'))['data']
          as Map<String, dynamic>?) ??
      {};

  /// Scheda completa del contatto (GET /api/contatto/by-codice/<codice>, come nel gestionale).
  static Future<Map<String, dynamic>> contattoStaff(String codice) async =>
      ((await _getCorpo('/api/contatto/by-codice/${Uri.encodeComponent(codice)}'))['contatto'] as Map<String, dynamic>?) ??
      {};

  /// Corpo di un indirizzo del gestionale che non manda sempre «success» (es. i suggerimenti).
  static Future<Map<String, dynamic>> _getCorpoLibero(String percorso) async {
    final r = await _manda(() async => http.get(_url(percorso), headers: await _intestazioni()));
    if (r.statusCode == 401) throw ErroreApi('chiave_non_valida', 401);
    if (r.statusCode >= 400) throw ErroreApi('generico', r.statusCode);
    final corpo = jsonDecode(utf8.decode(r.bodyBytes));
    return corpo is Map<String, dynamic> ? corpo : {'data': corpo};
  }

  static Future<void> esci() async {
    staff = false;
    perCliente = null;
    nomePerCliente = null;
    await Notifiche.disattiva();
    await Biometria.dimentica();
    try {
      await _manda(() async => http.post(_url('/app/api/esci'), headers: await _intestazioni()));
    } catch (_) {
      // anche senza rete l'uscita dal telefono deve riuscire
    }
    await ArchivioChiave.cancella();
    await ArchivioChiave.cancellaRuolo();
    // Nota 373 V41: al prossimo «Accedi con Google» si sceglie di nuovo l'account
    await AccessoGoogle.esci();
  }
}
