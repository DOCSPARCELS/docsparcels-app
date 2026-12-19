import 'dart:convert';

import 'package:docsparcels_app/schermate/le_mie_spedizioni.dart';
import 'package:docsparcels_app/servizi/api.dart';
import 'package:docsparcels_app/servizi/chiave.dart';
import 'package:docsparcels_app/stile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Nota 656: «bozza del cliente» solo per quelle fatte dal cliente; «Salva» dello staff fra le incomplete
http.Response _json(Object corpo) => http.Response.bytes(utf8.encode(jsonEncode(corpo)), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await ArchivioChiave.leggi();
  });

  Future<void> cerca(WidgetTester tester, String? ufficio) async {
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: Stile.tema(scuro: false),
        locale: const Locale('it'),
        supportedLocales: const [Locale('it')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const SchermataLeMieSpedizioni(modo: ModoElenco.trova, testo: '5558664'),
      ));
      await tester.pumpAndSettle();
    }, () => MockClient((r) async => _json({
          'success': true,
          'bozza_cliente': {'mos': 5558664, 'cliente': 'Prova', 'ufficio': ufficio},
        })));
  }

  testWidgets('Trova: bozza fatta dal cliente', (tester) async {
    await cerca(tester, null);
    expect(find.textContaining('bozza del cliente'), findsOneWidget);
  });

  testWidgets('Trova: bozza preparata in ufficio', (tester) async {
    await cerca(tester, 'Luca');
    expect(find.textContaining('preparata in ufficio da Luca'), findsOneWidget);
    expect(find.textContaining('bozza del cliente'), findsNothing);
  });

  test('«Salva» chiede di metterla fra le incomplete', () async {
    final chiamate = <String>[];
    await http.runWithClient(() => Api.incompletaDaBozzaStaff(77), () => MockClient((r) async {
          chiamate.add('${r.method} ${r.url.path}');
          return _json({'success': true, 'data': {'mos': 5600000}});
        }));
    expect(chiamate, ['POST /app/api/admin/bozza/77/incompleta']);
  });
}
