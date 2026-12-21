import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'admin/home_staff.dart';
import 'servizi/assistenza_remota.dart';
import 'servizi/biometria.dart';
import 'servizi/chiave.dart';
import 'servizi/lingua.dart';
import 'servizi/notifiche.dart';
import 'servizi/tema.dart';
import 'schermate/entrata.dart';
import 'schermate/profilo.dart';
import 'schermate/sblocco.dart';
import 'stile.dart';
import 'widget/avvio.dart';
import 'widget/cornice.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Configurazione da google-services.json (Android) / GoogleService-Info.plist (iPhone)
    await Firebase.initializeApp();
    // Toccando una notifica di spedizione si apre il suo dettaglio, dopo profilo e sblocco
    await Notifiche.ascoltaTocchi();
  } catch (_) {
    // senza Firebase l'app funziona lo stesso, solo senza notifiche
  }
  // Con una chiave gia' salvata si apre il profilo (o prima lo sblocco con Face ID /
  // impronta, se scelto); se la chiave non vale piu', il profilo riporta all'entrata.
  await LinguaApp.carica();
  await TemaApp.carica();
  final chiave = await ArchivioChiave.leggi();
  final conChiave = chiave != null && chiave.isNotEmpty;
  // Nota 510 V3: l'admin passa sempre dallo sblocco con Face ID o impronta.
  // Nota 677: l'operatore solo se all'entrata l'ha usato (telefono con Face ID o impronta),
  // come i clienti che l'hanno scelto; senza, si apre direttamente la sua home.
  final staff = conChiave && await ArchivioChiave.eStaff();
  final admin = staff && await ArchivioChiave.ruolo() == 'admin';
  final conSblocco = conChiave && (admin || await Biometria.scelta() == 'si');
  runApp(AppDocsParcels(conChiave: conChiave, conSblocco: conSblocco, staff: staff));
}

class AppDocsParcels extends StatelessWidget {
  const AppDocsParcels({super.key, required this.conChiave, this.conSblocco = false, this.staff = false});

  final bool conChiave;
  final bool conSblocco;

  /// Nota 510 V3: chi e' entrato e' admin o operatore
  final bool staff;

  @override
  Widget build(BuildContext context) {
    // Lingua (nota 372) e tema (nota 373 V3) scelti nel profilo cambiano tutta l'app subito;
    // senza scelta valgono quelli del telefono
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: TemaApp.scelta,
      builder: (_, tema, __) => ValueListenableBuilder<Locale?>(
        valueListenable: LinguaApp.scelta,
        builder: (_, lingua, __) => MaterialApp(
          title: "Doc's & Parcels",
          debugShowCheckedModeBanner: false,
          navigatorKey: Notifiche.navigatore,
          // nota 434 V50 V33: la home sa quando e' in vista (telefono ed email nella sua testata)
          navigatorObservers: [CorniceApp.osservatore],
          theme: Stile.tema(scuro: false),
          darkTheme: Stile.tema(scuro: true),
          themeMode: tema,
          // Nota 373 V14: Stile.grigio segue il tema davvero attivo (anche con «Automatico»)
          builder: (contesto, figlio) {
            Stile.temaScuro = Theme.of(contesto).brightness == Brightness.dark;
            // Nota 434 V20: barra blu in cima e riga «Doc's & Parcels ®» in fondo su tutte le schermate
            // Nota 434 V29: a ogni apertura 3 secondi di mappamondo, poi l'app
            // Nota 538 V2: assistenza remota (codice, copia delle schermate, freccia di Luca)
            return AssistenzaRemota(child: VeloAvvio(child: CorniceApp(child: figlio ?? const SizedBox.shrink())));
          },
          locale: lingua,
          supportedLocales: const [Locale('it'), Locale('en', 'GB'), Locale('es'), Locale('fr'), Locale('de')],
          // Telefono in inglese (anche americano): inglese britannico, date giorno-mese-anno (nota 373 V6)
          localeResolutionCallback: (telefono, supportate) {
            final codice = telefono?.languageCode ?? 'it';
            return supportate.firstWhere((l) => l.languageCode == codice, orElse: () => const Locale('it'));
          },
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          // --dart-define=PROVA_ENTRATA=true: solo per le prove, apre l'accesso senza togliere la chiave
          home: const bool.fromEnvironment('PROVA_ENTRATA')
              ? const SchermataEntrata()
              : conSblocco
                  ? const SchermataSblocco()
                  : conChiave
                      ? (staff ? const SchermataHomeStaff() : const SchermataProfilo())
                      : const SchermataEntrata(),
        ),
      ),
    );
  }
}
