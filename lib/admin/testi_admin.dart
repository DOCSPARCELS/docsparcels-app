/// Nota 510 V3: testi della parte admin e operatori. Solo in italiano (decisione di Luca,
/// nota 510 V2): per questo stanno qui e non in testi.dart, che ha le 5 lingue dei clienti.
class TestiAdmin {
  static const _testi = <String, String>{
    // home
    'ciao': 'Ciao',
    'ruolo_admin': 'Amministratore',
    'ruolo_operatore': 'Operatore',
    'da_confermare': 'Da confermare',
    'in_attesa': 'in attesa',
    'richieste_modulo': 'dal modulo',
    'incomplete': 'incomplete',
    'spedizioni': 'Spedizioni',
    'nuova_spedizione': 'Nuova spedizione',
    'preventivo': 'Preventivo',
    'contatti': 'Contatti',
    'fatture': 'Fatture',
    'esci': 'Esci',
    'esci_domanda': "Vuoi uscire dall'app?",
    'annulla': 'Annulla',
    'riprova': 'Riprova',
    'errore_caricamento': 'Non è stato possibile caricare i dati. Riprova.',
    'errore_rete': 'Connessione assente. Riprova.',
    'nessuna_card': 'Con i tuoi permessi del gestionale qui non c\'è ancora niente da usare.',
    // schermata dei passi successivi
    'in_arrivo': 'In arrivo',
    'in_arrivo_testo': 'Questa parte dell\'app arriva con i prossimi aggiornamenti.',
    // Trova
    'trova': 'Trova',
    'trova_suggerimento': 'MOS, AWB, telefono o società',
    'cerca': 'Cerca',
    'nessun_risultato': 'Nessuna spedizione trovata',
    'spedizioni_trovate': 'spedizioni trovate',
    'gestionale_vecchio': 'Gestionale vecchio',
    'bozza_cliente': 'Bozza del cliente',
    'bozza_testo': 'È una bozza del cliente: non è ancora una spedizione.',
    'dettaglio_in_arrivo': 'Il dettaglio completo arriva con il prossimo aggiornamento.',
    // dati principali della spedizione
    'data': 'Data',
    'stato': 'Stato',
    'vettore': 'Vettore',
    'servizio': 'Servizio',
    'awb': 'AWB',
    'mittente': 'Mittente',
    'destinatario': 'Destinatario',
    'colli': 'Colli',
    'peso_tassato': 'Peso tassato',
    'totale': 'Totale',
    // entrata e sblocco
    'biometria_obbligatoria':
        'Per usare l\'app come admin o operatore servono Face ID o l\'impronta attivi sul telefono.',
    'sblocco_obbligatorio': 'Per entrare serve lo sblocco con Face ID o impronta.',
  };

  static String t(String chiave) => _testi[chiave] ?? chiave;
}
