import 'dart:convert';

import 'package:docsparcels_app/servizi/api.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/testi.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 638 V2: admin e operatori entrano anche con Google e Apple. L'app dice al gestionale
/// che ha l'area dello staff e ricorda il ruolo, come con la password.
http.Response _json(Object corpo, [int stato = 200]) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), stato,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
  });

  Future<Map<String, dynamic>> manda(Future<void> Function() chiamata, String ruolo) async {
    late Map<String, dynamic> corpo;
    await http.runWithClient(() async => chiamata(), () => MockClient((r) async {
          corpo = {'percorso': r.url.path, ...(jsonDecode(r.body) as Map).cast<String, dynamic>()};
          return _json({
            'success': true,
            'data': {
              'chiave': 'k',
              'utente': {'ruolo': ruolo}
            }
          });
        }));
    return corpo;
  }

  test('Google da admin: area_staff nella richiesta e ruolo ricordato', () async {
    final corpo = await manda(() => Api.entraGoogle('gettone', 'it'), 'admin');
    expect(corpo['percorso'], '/app/api/entra-google');
    expect(corpo['area_staff'], true);
    expect(corpo['id_token'], 'gettone');
    expect(await ArchivioChiave.eStaff(), true);
  });

  test('Apple e collegamento con la password: area_staff nella richiesta', () async {
    expect((await manda(() => Api.entraApple({'id_token': 'a'}, 'it'), 'operatore'))['area_staff'], true);
    final corpo = await manda(() => Api.collega('google', {'id_token': 'g'}, 'x', 'y', 'it'), 'operatore');
    expect(corpo['percorso'], '/app/api/collega-google');
    expect(corpo['area_staff'], true);
  });

  test('un cliente con Google resta un cliente', () async {
    await manda(() => Api.entraGoogle('gettone', 'it'), 'cliente');
    expect(await ArchivioChiave.eStaff(), false);
  });

  test('il rifiuto dello staff ha il suo testo in tutte le lingue', () {
    for (final lingua in ['it', 'en', 'es', 'fr', 'de']) {
      expect(Testi.chiavi(lingua), contains('errore_app_senza_area_staff'));
    }
  });
}
