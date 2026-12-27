import 'package:flutter/material.dart';

/// Colori del gestionale: pulsanti verde scuro, il resto verde chiaro, angoli a 2 px.
/// Nota 434 V20: carattere Montserrat, come il sito (prima Raleway). Per prezzi, MOS e date
/// Nota 434 V50 V36: cifre normali (proporzionali), non piu' tutte larghe uguali.
/// Due temi, chiaro e scuro (nota 373 V3): i colori che cambiano col tema si leggono
/// con context.colori, mai fissi nelle schermate.
class Stile {
  static const Color verdePulsanti = Color(0xFF1A6B3C);

  /// Nota 434 V20: blu della barra in alto (telefono ed email), della riga in fondo,
  /// del riquadro del credito e del pulsante «Spedisci» dentro le tariffe
  static const Color blu = Color(0xFF16163F);

  /// Nota 434 V20: rosso del pulsante Elimina, come «Elimina spedizione» del gestionale
  static const Color rossoElimina = Color(0xFFC72231);
  static const Color verde = Color(0xFF4CAF50);

  /// Nota 434 V6: verde delle scritte (importi, titoli, link). Nel tema chiaro piu' scuro, perche'
  /// il #4CAF50 sul bianco si legge poco; nel tema scuro resta il verde chiaro. I pulsanti non cambiano.
  static Color get verdeTesto => temaScuro ? verde : const Color(0xFF2E7D32);
  /// Testi secondari. Nota 373 V14: nel tema chiaro un grigio scuro ben leggibile sul bianco,
  /// nel tema scuro com'era. [temaScuro] lo aggiorna l'app a ogni cambio di tema (main.dart).
  static bool temaScuro = false;

  /// Nota 434 V31: azzurro del campo Assicurazione (form spedizione admin: #03A9F4); nel tema
  /// scuro una versione piu' chiara, leggibile sul grigio #3D3D3D
  static Color get azzurroAssicurazione => temaScuro ? const Color(0xFF4FC3F7) : const Color(0xFF03A9F4);
  static const Color grigioChiaro = Color(0xFF5C5C5C);
  /// Nota 434 V20: nel tema scuro (un solo grigio #3d3d3d) le scritte grigie sono piu' chiare
  static const Color grigioScuro = Color(0xFFE0E0E0);
  static Color get grigio => temaScuro ? grigioScuro : grigioChiaro;
  static const Color rosso = Color(0xFFD10001);

  /// Nota 725 V3: avvisi che non bloccano (CAP non trovato per quella citta')
  static const Color avviso = Color(0xFFE8650A);

  /// Nota 434 V50 V35: matita (modifica) arancione e cestino (elimina) rosso, ovunque
  static const Color matita = Color(0xFFF5A623);
  static const Color cestino = Color(0xFFD32F2F);

  /// Icone dei PDF (nota 373 V8)
  static const Color rossoLeggero = Color(0xFFE57373);
  static const BorderRadius angoli = BorderRadius.all(Radius.circular(2));

  /// Bordo dei pulsanti con contorno (Indietro e simili). Nota 434 V20: pieno, del verde delle scritte
  static Color get bordoVerde => verdeTesto;

  /// Nota 390: sfondo della home nel tema chiaro, un po' piu' scuro del bianco
  static const Color sfondoHomeChiaro = Colors.white; // 24.11.26: home chiara tutta bianca

  /// 24.11.26: fondo grigio leggerissimo dei quadrati e del credito nella home chiara
  static const Color voceHomeChiaro = Color(0xFFF4F5F6);

  /// Fondo del tema scuro (lo usano anche le pagine come il pagamento myPOS). Nota 434 V20: niente nero
  static const Color sfondo = Color(0xFF4A4E55); // nota 434 V50 V35: grigio nuovo (era #3D3D3D)

  static ThemeData tema({required bool scuro}) {
    final c = scuro ? Colori.scuro : Colori.chiaro;
    final base = ThemeData(brightness: scuro ? Brightness.dark : Brightness.light, useMaterial3: true, fontFamily: 'Montserrat');
    // Nota 434 V50 V36: cifre normali, vicine (non piu' tutte larghe uguali come nella nota 373)
    const cifre = [FontFeature.proportionalFigures()];
    TextStyle? conCifre(TextStyle? s) => s?.copyWith(fontFeatures: cifre);
    TextTheme temaTesti(TextTheme t) => t.copyWith(
          displayLarge: conCifre(t.displayLarge),
          displayMedium: conCifre(t.displayMedium),
          displaySmall: conCifre(t.displaySmall),
          headlineLarge: conCifre(t.headlineLarge),
          headlineMedium: conCifre(t.headlineMedium),
          headlineSmall: conCifre(t.headlineSmall),
          titleLarge: conCifre(t.titleLarge),
          titleMedium: conCifre(t.titleMedium),
          titleSmall: conCifre(t.titleSmall),
          bodyLarge: conCifre(t.bodyLarge),
          bodyMedium: conCifre(t.bodyMedium),
          bodySmall: conCifre(t.bodySmall),
          labelLarge: conCifre(t.labelLarge),
          labelMedium: conCifre(t.labelMedium),
          labelSmall: conCifre(t.labelSmall),
        );
    return base.copyWith(
      textTheme: temaTesti(base.textTheme).apply(bodyColor: c.testo, displayColor: c.testo),
      primaryTextTheme: temaTesti(base.primaryTextTheme),
      scaffoldBackgroundColor: c.fondo,
      colorScheme: base.colorScheme.copyWith(primary: verde, secondary: verde, surface: c.card),
      appBarTheme: AppBarTheme(
        backgroundColor: c.barra,
        foregroundColor: c.testo,
        surfaceTintColor: Colors.transparent,
        // Nota 434 V20: riga sottile sotto la barra col logo
        shape: Border(bottom: BorderSide(color: c.bordo)),
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dialogTheme: DialogThemeData(backgroundColor: c.card, surfaceTintColor: Colors.transparent),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.card, surfaceTintColor: Colors.transparent),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.barra,
        surfaceTintColor: Colors.transparent,
        indicatorColor: verde.withValues(alpha: 0.18),
        iconTheme: WidgetStateProperty.resolveWith(
            (s) => IconThemeData(color: s.contains(WidgetState.selected) ? verde : (scuro ? grigioScuro : grigioChiaro))),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? verde : (scuro ? grigioScuro : grigioChiaro))),
      ),
      dividerColor: c.bordo,
      // Nota 434 V20: campi col bordo sottile (stesso fondo delle schede); il verde solo mentre si scrive.
      // I campi mancanti restano col bordo rosso (lo mettono le schermate).
      inputDecorationTheme: InputDecorationTheme(
        // Nota 434 V50 V35: etichetta sempre sul bordo del campo (lo interrompe), anche col campo vuoto
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: c.fondoCampi,
        border: OutlineInputBorder(borderRadius: angoli, borderSide: BorderSide(color: c.bordoCampi)),
        enabledBorder: OutlineInputBorder(borderRadius: angoli, borderSide: BorderSide(color: c.bordoCampi)),
        focusedBorder: const OutlineInputBorder(borderRadius: angoli, borderSide: BorderSide(color: verde)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scuro ? verde : const Color(0xFF2E7D32),
          side: BorderSide(color: scuro ? verde : const Color(0xFF2E7D32)),
          shape: const RoundedRectangleBorder(borderRadius: angoli),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: verdePulsanti,
          foregroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: angoli),
          minimumSize: const Size.fromHeight(48),
        ),
      ),
      chipTheme: ChipThemeData(
        // Nota 434 V50 V35: filtri sul fondo della pagina col bordo sottile (nel tema scuro erano quasi neri)
        backgroundColor: c.fondo,
        side: BorderSide(color: c.bordo),
        selectedColor: verde.withValues(alpha: 0.25),
        shape: const RoundedRectangleBorder(borderRadius: angoli),
      ),
    );
  }
}

/// I colori che cambiano fra tema chiaro e scuro.
class Colori {
  const Colori({
    required this.fondo,
    required this.card,
    required this.bordo,
    required this.bordoCampi,
    required this.barra,
    required this.testo,
    required this.cerchioIcona,
    required this.fondoCampi,
    required this.grigioLeggero,
    required this.fascia,
  });

  final Color fondo;
  final Color card;
  final Color bordo;
  final Color bordoCampi;
  final Color barra;
  final Color testo;

  /// Fondo dei cerchi delle icone nelle card (quello della voce principale e' verdePulsanti)
  final Color cerchioIcona;

  /// Fondo dei campi (nota 373 V13): appena diverso dallo sfondo, al posto del riquadro
  final Color fondoCampi;

  /// Scritte che lasciano risaltare quello che hanno accanto, es. «MOS» (nota 373 V23)
  final Color grigioLeggero;

  /// Nota 434 V50 V35: fascia in alto delle card (data, numero, stato) e fondo dei pulsanti grigi
  /// come «Etichetta» e «Scarica PDF»
  final Color fascia;

  /// Nota 434 V20 (proposta V14): un solo grigio per fondo, schede, barre, menu e campi;
  /// le parti si staccano solo coi bordi sottili #6e6e6e. Niente nero.
  /// Nota 434 V50 V35: il grigio nuovo delle immagini decise (#4A4E55), bordi #666B74, fascia #5D6170
  static const scuro = Colori(
    fondo: Color(0xFF4A4E55),
    card: Color(0xFF4A4E55),
    bordo: Color(0xFF666B74),
    bordoCampi: Color(0xFF7A7F88),
    barra: Color(0xFF4A4E55),
    testo: Colors.white,
    cerchioIcona: Color(0xFF23462D),
    fondoCampi: Color(0xFF4A4E55),
    grigioLeggero: Color(0xFFC8C8C8),
    fascia: Color(0xFF5D6170),
  );

  /// Nota 434 V20 (proposta V10/V17): fondo grigio chiarissimo, schede e campi bianchi, testo blu notte
  /// Nota 434 V50 V35: fondo bianco come nelle immagini decise, fascia delle card #F0F1F5
  static const chiaro = Colori(
    fondo: Colors.white,
    card: Colors.white,
    bordo: Color(0xFFE2E2E2),
    bordoCampi: Color(0xFFD5D5D5),
    barra: Colors.white,
    testo: Color(0xFF16163F),
    cerchioIcona: Color(0xFFDCEFE0),
    fondoCampi: Colors.white,
    grigioLeggero: Color(0xFF7A7A7A), // nota 434 V6: piu' leggibile sul bianco
    fascia: Color(0xFFF0F1F5),
  );
}

extension ColoriDelTema on BuildContext {
  bool get temaScuro => Theme.of(this).brightness == Brightness.dark;

  Colori get colori => temaScuro ? Colori.scuro : Colori.chiaro;
}
