/// Indirizzo del gestionale e versione dell'app.
class Config {
  /// Per le prove sull'emulatore si compila con --dart-define=SERVER=http://10.0.2.2:5003
  /// (il Flask del PC); senza, l'app parla col gestionale online.
  static const String indirizzo = String.fromEnvironment('SERVER', defaultValue: 'https://my.docsparcels.com');

  /// Nota 638: true solo nell'app «DocsParcels Prova» (--dart-define=PROVA=true nel flusso ios-prova di
  /// Codemagic). Il telefono si registra con la versione «-prova»: il sito di prova manda le notifiche
  /// solo a questi telefoni, mai a quelli dei clienti.
  static const bool prova = bool.fromEnvironment('PROVA');
  static const String versione = prova ? '0.1.0-prova' : '0.1.0';

  /// Accedi con Google (nota 373 V41): ID client OAuth del progetto Google Cloud
  /// silken-airfoil-305903. Sono pubblici; il segreto del client non serve all'app.
  static const String googleClientWeb = '597046259972-rch4e02d5v169nlfagbcmlpk89lkcbuh.apps.googleusercontent.com';
  /// Nota 638: l'app di prova ha il suo client iOS (--dart-define=GOOGLE_IOS). Deve essere lo stesso
  /// dello schema URL in Info.plist, altrimenti iOS chiude l'app appena si tocca «Accedi con Google».
  static const String googleClientIos = String.fromEnvironment('GOOGLE_IOS',
      defaultValue: '597046259972-lp3jsmugv9dgqmfd7ueq380tehpmfirc.apps.googleusercontent.com');
}
