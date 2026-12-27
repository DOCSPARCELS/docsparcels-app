import 'package:flutter/widgets.dart';

/// Testi dell'app in italiano, inglese, spagnolo, francese e tedesco. Solo la prima
/// lettera maiuscola, «email» sempre minuscola. I codici d'errore sono quelli del gestionale.
class Testi {
  Testi(this.lingua);

  final String lingua;

  static const lingue = ['it', 'en', 'es', 'fr', 'de'];

  static Testi di(BuildContext context) {
    final codice = Localizations.localeOf(context).languageCode;
    return Testi(_tutti.containsKey(codice) ? codice : 'it');
  }

  String t(String chiave) => _tutti[lingua]?[chiave] ?? _tutti['it']![chiave] ?? chiave;

  /// Messaggio per un codice d'errore del gestionale.
  String errore(String? codice) {
    final chiave = 'errore_${codice ?? 'generico'}';
    return _tutti['it']!.containsKey(chiave) ? t(chiave) : t('errore_generico');
  }

  /// Per le prove: le chiavi di ogni lingua devono essere le stesse dell'italiano.
  static Set<String> chiavi(String lingua) => _tutti[lingua]!.keys.toSet();

  static const Map<String, Map<String, String>> _tutti = {
    'it': {
      'domanda_biometria': "Vuoi usare Face ID o l'impronta per entrare le prossime volte?",
      'motivo_sblocco': "Sblocca per entrare in Doc's & Parcels",
      'sblocco_titolo': 'Verifica richiesta',
      'sblocco_suggerimento': 'Conferma la tua identità',
      'annulla': 'Annulla',
      // Nota 538 V2: assistenza remota nell'app
      'assistenza_remota': 'Assistenza remota',
      'assistenza_richiedi': 'Richiedi assistenza remota',
      'assistenza_detta': "Detta questo codice all'operatore al telefono: potrà vedere la tua app per aiutarti.",
      'assistenza_chiede': '{operatore} chiede di vedere la tua app per aiutarti. Se siete al telefono, detta questo codice.',
      'assistenza_solo_app': 'Vedrà solo questa app, mai le altre. Password e dati della carta restano coperti.',
      'assistenza_rifiuta': 'Rifiuta',
      'assistenza_in_corso': 'Assistenza con {operatore}',
      'assistenza_non_riuscita': 'Non riesco a chiedere assistenza, riprova',
      'sblocca': 'Sblocca',
      'usa_password': 'Entra con email e password',
      'email': 'email o nome utente',
      'password': 'Password',
      'entra': 'Entra',
      'esci': 'Esci',
      'conferma_uscita': "Vuoi uscire dall'app su questo telefono?",
      'si': 'Sì',
      'no': 'No',
      'ciao': 'Ciao',
      'codice_cliente': 'Codice cliente',
      'saldo': 'Credito disponibile',
      'saldo_non_attivo': 'Credito prepagato non attivo',
      'aggiorna': 'Aggiorna',
      'nuova_spedizione': 'Nuova spedizione',
      // 23.11.26: scritte brevi delle voci della home
      'home_spedizione': 'Spedizione',
      'home_spedisci': 'Spedisci', // nota 641 V2
      'home_calcola': 'Calcola',
      'lettera_vettura': 'Lettera di vettura', // nota 434 V50 V35
      'peso_totale': 'Peso totale',
      'peso_reale': 'Peso', // nota 434 V50 V41 V2
      'dimensioni': 'Dimensioni',
      'peso_dimensioni': 'Peso e dimensioni',
      'mittente': 'Mittente',
      'destinatario': 'Destinatario',
      'colli_titolo': 'Colli',
      'servizio': 'Servizio',
      'ritiro': 'Ritiro',
      'riepilogo': 'Riepilogo',
      'avanti': 'Avanti',
      'indietro': 'Indietro',
      'invia_richiesta': 'Invia la richiesta',
      'scegli_da_rubrica': 'Scegli dalla rubrica',
      'cerca_rubrica': 'Cerca nella rubrica',
      'rubrica_vuota': 'Nessun contatto trovato',
      'salva_in_rubrica': 'Salva in rubrica',
      'rubrica_non_salvata': 'Contatto non salvato in rubrica',
      'societa': 'Società',
      'nome': 'Nome',
      'indirizzo': 'Indirizzo',
      'provincia': 'Prov.',
      'telefono': 'Telefono',
      'email_campo': 'email',
      'cap_citta_errore': 'Il CAP {cap} non corrisponde a {citta}: correggilo',
      'provincia_non_riconosciuta': 'Provincia «{p}» non riconosciuta: scrivi la sigla di 2 lettere (es. RM)',
      'cellulare_dest_non_valido': 'Il cellulare del destinatario {numero} non è valido: correggilo per andare avanti.',
      'cellulare_bordo_dest': 'Cellulare del destinatario non valido',
      'cellulare_mitt_non_valido': 'Il cellulare del mittente {numero} non è valido: correggilo per andare avanti.',
      'cellulare_bordo_mitt': 'Cellulare del mittente non valido',
      'cellulare_nove_cifre': 'Sei sicuro che il cellulare abbia 9 cifre? Il numero indicato è {numero}.',
      'si_e_questo': 'Sì, è questo',
      'no_correggo': 'No, correggo',
      'manca_civico': 'Manca il numero civico: aggiungilo dopo la via (o scrivi snc se non esiste)',
      'imballaggio': 'Imballaggio',
      'descrizione_contenuto': 'Descrizione del contenuto',
      'destinatario_e': 'Il destinatario è',
      'azienda': "Un'azienda",
      'privato': 'Un privato',
      'fuori_ue_dal_sito': "Per le spedizioni di merce fuori dall'Unione Europea servono i dati per la dogana: completala dal computer",
      'scegli_servizio': 'Scegli un servizio',
      'punto_partenza': 'Centro autorizzato di partenza', // nota 464 V7
      'punto_arrivo': 'Centro autorizzato di consegna', // nota 464 V7
      'scegli_punto': 'Scegli il punto per questo servizio',
      'etichetta_home_point': "Consegna in un centro autorizzato", // nota 461 V3
      'etichetta_domicilio': 'Consegna a domicilio', // nota 464 V7
      'etichetta_point_home': "Partenza da un centro autorizzato", // nota 461 V3
      'etichetta_point_point': "Partenza e consegna in un centro autorizzato", // nota 461 V3
      'togli_punto': "Togli il punto", // nota 461 V3
      'cambia_punto': "Cambia", // nota 462 V2
      'profilo_sola_lettura': "Profilo dimostrativo: puoi guardarlo, ma non modificarlo.", // nota 532
      'punto_tolto_servizio': "Il punto scelto è stato tolto: questo servizio consegna all'indirizzo del destinatario.", // nota 510 V27
      'punto_non_valido': "Il punto scelto non è più disponibile con questo servizio o con i nuovi dati: scegline un altro.", // nota 461 V3
      'servizio_preventivo_non_disponibile': "Il servizio scelto nel preventivo non è disponibile con questi dati: scegli un altro servizio.", // nota 530
      'prezzo_ricalcolato': "Il prezzo è stato ricalcolato con le tue scelte: controlla il totale e premi di nuovo Invia.", // nota 530
      'nessun_punto': 'Nessun punto disponibile per questo servizio',
      'data_spedizione': 'Data della spedizione',
      'vuoi_ritiro': 'Vuoi che passiamo a ritirare?',
      'senza_ritiro_testo': 'Porterai tu il pacco al corriere o al punto scelto',
      'avviso_ore_11': 'Le richieste dopo le 11 passano al giorno lavorativo successivo', // nota 436 V2
      'porta_al_punto': 'Porterai il pacco al centro autorizzato di partenza:', // nota 464 V7
      'scegli_ritiro': 'Scegli se vuoi il ritiro',
      'giorno_ritiro': 'Giorno del ritiro',
      'limite_ritiro': 'Il ritiro si può prenotare al massimo entro 4 giorni lavorativi',
      'mattino_dalle': 'Mattino dalle',
      'pomeriggio_dalle': 'Pomeriggio dalle',
      'alle': 'Alle',
      'pronti_dalle': 'Pronti dalle',
      'punto_ritiro': 'Punto di ritiro', // nota 434 V50 V35
      'note_ritiro': 'Note ritiro', // nota 434 V50 V35
      // nota 434 V50 V35: fatture e ritiri
      'ritiri_presso': 'Ritiro presso',
      'ritiri_peso_totale': 'Peso totale',
      'ritiri_peso_dimensioni': 'Peso e dimensioni',
      'fatture_imponibile': 'Imponibile',
      'fatture_non_imponibile': 'Non imponibile', // nota 434 V50 V46
      'fatture_scarica_pdf': 'Scarica PDF',
      'fatture_pagamento': 'Pagamento',
      'totale': 'Totale',
      'come_paghi': 'Pagamento',
      'paga_credito': 'Credito',
      'credito_residuo': 'Credito disponibile',
      'paga_carta': 'Carta',
      'paga_bonifico': 'Bonifico',
      'scegli_pagamento': 'Scegli come pagare',
      'spedizione_inviata': 'Richiesta inviata: spedizione {n}',
      'pagamento_carta': 'Pagamento con carta',
      'pagamento_riuscito': 'Pagamento riuscito: spedizione {n} inviata',
      'pagamento_non_riuscito': 'Pagamento non riuscito',
      'pagamento_non_completato': 'Pagamento non completato',
      'pagamento_riprova_testo': 'La spedizione è in attesa di pagamento. Puoi riprovare ora o tornare alla bozza e pagare più tardi.',
      'riprova': 'Riprova',
      'torna_alla_bozza': 'Torna alla bozza',
      'pagamento_annullato_bozza': "La spedizione è tornata tra le bozze: la trovi anche nell'area cliente del sito",
      'bonifico_testo': 'Per completare il pagamento fai un bonifico con questi dati:',
      'banca': 'Banca',
      'intestato_a': 'Intestato a',
      'importo': 'Importo',
      'causale': 'Causale',
      'copia': 'Copia',
      'ok': 'Ok',
      'preventivo_veloce': 'Preventivo', // nota 434 V50 V35: senza «veloce»
      'partenza': 'Partenza',
      'arrivo': 'Arrivo',
      'nazione': 'Nazione',
      'cap': 'CAP',
      'citta': 'Città',
      'cerca_nazione': 'Cerca la nazione',
      'nessuna_nazione': 'Nessuna nazione trovata',
      'documenti': 'Documenti',
      'in_lavorazione': 'In lavorazione',
      'in_richiesta': 'In richiesta', // nota 652: come il sito
      'merce': 'Merce',
      'collo': 'Collo',
      'peso_kg': 'Peso (kg)',
      'lunghezza_cm': 'Lung.',
      'larghezza_cm': 'Larg.',
      'altezza_cm': 'Alt.',
      'aggiungi_collo': 'Aggiungi collo',
      'togli_collo': 'Togli collo',
      'calcola': 'Calcola',
      'tariffe': 'Tariffe',
      'iva_inclusa': 'IVA incl.',
      'area_remota': 'Area remota', // nota 457 V3
      'picco_stagionale': 'Picco stagionale', // nota 561
      'errore_campi_mancanti': 'Completa i campi in rosso',
      'errore_nessuna_tariffa': 'Nessuna tariffa per questa tratta',
      'errore_documenti_oltre_peso': 'I documenti possono pesare al massimo 2,5 kg: scegli Merce',
      'le_mie_spedizioni': 'Le mie spedizioni',
      'filtro_tutte': 'Tutte',
      'filtro_transito': 'In transito',
      'filtro_consegnate': 'Consegnate',
      'filtro_bozze': 'Bozze',
      'stato_bozza': 'Bozza', // nota 390
      'contatti': 'Contatti', // 24.11.26
      'notifiche': 'Notifiche', // nota 392 V2
      'segna_tutte_lette': 'Segna tutte come lette',
      'tastiera_fine': 'Fine', // nota 638
      'nessuna_notifica': 'Nessuna notifica',
      'x_di_y': '{x} di {y}', // nota 550
      'spedisci_a_contatto': 'Spedisci a questo indirizzo',
      'ricevi_da_contatto': 'Ricevi da questo indirizzo', // nota 434 V50 V35
      'account_sezione': 'Account', // nota 434 V50 V35
      'codice_iva': 'Codice IVA', // nota 434 V50 V35
      'cerca_spedizione': 'Cerca per MOS, AWB, destinatario o città',
      'filtro_data': 'Filtra per data',
      'torna_su': 'Torna su',
      'togli_date': 'Togli le date',
      'nessuna_spedizione': 'Nessuna spedizione',
      'da_completare_sul_sito': 'Questa spedizione va completata dal sito, nell\'area cliente.',
      'chiudi': 'Chiudi',
      'spedizione_non_trovata': 'Spedizione non trovata',
      'tracciamento': 'Tracciamento',
      'nessun_passaggio': 'Ancora nessun passaggio',
      'documenti_spedizione': 'Documenti',
      'nessun_documento': 'Nessun documento disponibile',
      'doc_etichetta': 'Etichetta',
      'doc_proforma': 'Fattura proforma',
      'doc_reso': 'Codice QR per il reso',
      'doc_allegato': 'Allegato',
      'documento_non_disponibile': 'Documento non disponibile',
      'documento_non_apribile': 'Il documento non si apre su questo telefono',
      'solo_mittente': 'Questa spedizione la paga un altro cliente: la vedi come mittente, in sola lettura.',
      'invia_etichetta_mittente': 'Invia etichetta al mittente',
      'invia_per_email': 'Per email',
      'email_mittente': 'email del mittente',
      'invia': 'Invia',
      'email_non_valida': 'Scrivi un indirizzo email valido',
      'etichetta_inviata': 'Etichetta inviata',
      'pagamenti_fatture': 'Fatture e pagamenti',
      'da_pagare': 'Da pagare',
      'fatture': 'Fatture',
      'credito': 'Credito',
      'metodo_credito': 'Con il credito prepagato',
      'metodo_carta': 'Con carta',
      'metodo_bonifico': 'Con bonifico',
      'pagamento_ok': 'Pagamento riuscito',
      'paga_con_bonifico': 'Paga con bonifico',
      'pagato_col_credito': 'Pagato con il credito prepagato',
      'paga_entro': 'Paga entro il',
      'paga': 'Paga',
      // nota 434 V7
      'calcola_preventivo': 'Calcola un preventivo',
      'traccia_spedizione': 'Traccia una spedizione',
      'traccia_numero': 'Numero AWB o MOS',
      'traccia': 'Traccia',
      'traccia_non_trovata': 'Nessuna spedizione con questo numero',
      'traccia_troppe_ricerche': 'Troppe ricerche: riprova fra qualche minuto',
      'traccia_numero_non_valido': 'Scrivi un numero AWB o MOS valido',
      'traccia_corriere_non_risponde': 'Il corriere non risponde: i passaggi potrebbero non essere aggiornati',
      'consegnata_il': 'Consegnata il',
      'consegna_prevista': 'Consegna prevista',
      'registrati_per_spedire': 'Registrati per spedire',
      'accedi': 'Accedi',
      'prezzi_pubblici': 'Prezzi del listino pubblico: entrando con il tuo account vedi i tuoi prezzi.',
      'parola_elimina': 'elimina',
      'elimina_scrivi_parola': 'Ultima conferma: scrivi «{parola}» per eliminare il tuo account.',
      // nota 434 V6
      'non_hai_account': 'Non hai un account?',
      'registrati': 'Registrati',
      'misure': 'Misure',
      'contenuto': 'Contenuto',
      'orari_ritiro': 'Orari del ritiro',
      'orario_dalle_alle': "L'orario «dalle» deve essere prima di quello «alle»",
      'fuori_ue_avviso': "Destinazione fuori dall'Unione Europea: per la merce ti chiediamo i dati per la dogana insieme ai colli", // nota 434 V29
      'copertura_documenti': 'Assicura i documenti', // nota 434 V29
      'assicurazione_costo': "Costa il {percentuale} del valore, minimo {minimo}. Lascia vuoto se non vuoi l'assicurazione.",
      'elim_conferma_riserva': "Vuoi chiedere l'eliminazione di questa spedizione? La conferma l'agenzia.",
      'elim_richiesta_inviata_riserva': "Richiesta inviata: l'agenzia eliminerà la spedizione e ti avviserà.",
      'stato_richiesta_elim': 'Richiesta eliminazione', // nota 652
      'copiato': 'Copiato',
      'apri_mappa': 'Apri la mappa',
      'fattura': 'Fattura',
      'scadenza': 'Scadenza',
      'filtro_fatture_tutte': 'Tutte',
      'filtro_fatture_da_pagare': 'Da pagare',
      'filtro_fatture_pagate': 'Pagate',
      'nessuna_fattura': 'Nessuna fattura',
      'nota_credito': 'Nota di credito',
      'fattura_pagata': 'Pagata',
      'fattura_scaduta': 'Scaduta',
      'fattura_da_pagare': 'Da pagare',
      'data': 'Data',
      'pagata_il': 'Pagata il',
      'acconti': 'Acconti',
      'righe_fattura': 'Dettaglio',
      'apri_pdf': 'Apri il PDF',
      'ricarica_credito': 'Ricarica il credito',
      'ricarica_minima': 'La ricarica minima è di € 10,00',
      'ricarica_in_attesa': 'La ricarica comparirà nel credito appena registrata dal nostro ufficio.',
      'soglia_credito': 'Avvisami sotto',
      'mov_ricarica': 'Ricarica',
      'mov_storno': 'Storno',
      'mov_impegno': 'In richiesta',
      'mov_spedizione': 'Spedizione',
      'mov_addebito': 'Addebito',
      'ricariche': 'Ricariche',
      'costo_spedizione': 'Costo della spedizione',
      'invia_etichetta': 'Invia etichetta',
      'invia_etichetta_testo': "Scegli come mandare l'etichetta da stampare e attaccare al pacco.",
      'whatsapp': 'WhatsApp',
      'numero_whatsapp': 'Numero WhatsApp',
      'apri_whatsapp': 'Apri WhatsApp',
      // Nota 527: condividere il tracciamento
      'condividi': 'Condividi',
      'condividi_tracciamento_testo': 'Scegli come condividere il tracciamento: si apre con il messaggio già scritto e scegli tu a chi mandarlo.',
      'numero_tracciamento': 'Numero di tracciamento',
      'segui_spedizione': 'Segui la spedizione',
      'oggetto_tracciamento': 'Tracciamento spedizione',
      'soglia_avviso': 'Soglia di avviso',
      'notifica_soglia': 'Notifica soglia',
      'in_piu': 'in più',
      'accesso_biometrico': 'Entra con Face ID o impronta',
      'biometria_non_disponibile': 'Face ID o impronta non sono attivi su questo telefono: controlla le impostazioni del telefono',
      'biometria_non_riuscita': 'Sblocco non riuscito',
      'spedisci': 'Spedisci',
      'doc_etichetta_breve': 'Etichetta',
      'soglia_spiegazione': 'Quando il credito scende sotto questo importo ti mandiamo un avviso, così puoi ricaricarlo in tempo.',
      'prenota_ritiro': 'Prenota ritiro',
      'ritiri': "Ritiri",
      'nessun_ritiro': "Nessun ritiro",
      'vettore': "Vettore",
      'rit_prenotato': "Prenotato",
      'rit_da_prenotare': "In richiesta",
      'rit_annullato': "Annullato",
      'ritiro_duplicato': "Esiste già un ritiro allo stesso indirizzo per lo stesso giorno.",
      'indirizzo_ritiro': 'Dove ritiriamo',
      'corriere_ritiro': 'Corriere',
      'chiedi_ritiro': 'Chiedi il ritiro',
      'ritiro_richiesto': 'Richiesta di ritiro inviata',
      'tipologia': 'Tipologia',
      'formato_cap': 'Formato del CAP',
      'cap_non_trovato': 'CAP non trovato per questa città, controllalo', // nota 725 V3 (avviso, non blocca)
      'cap_incompleto': 'CAP incompleto, controllalo', // nota 725 V3 (blocca)
      'formato_cap_assente': 'Formato non indicato',
      'esempio': 'Esempio',
      'pulisci_campi': 'Pulisci campi',
      'inverti': 'Inverti partenza e arrivo',
      'ultime_spedizioni': 'Ultime spedizioni',
      // nota 434 V50 V33: box e card della home
      'home_da': 'Da',
      'home_a': 'A',
      'misure_sicuro': 'Sei sicuro delle misure? Questa scatola ha un peso volumetrico di {kg} kg',
      'correggi': 'Correggi',
      'prenotazione_ritiro': 'Prenotazione',
      'stato': 'Stato',
      'movimenti': 'Movimenti',
      'nessun_movimento': 'Nessun movimento',
      'il_mio_profilo': 'Il mio profilo',
      'il_mio_account': 'Il mio account',
      'la_mia_scheda': 'La mia scheda',
      'cognome': 'Cognome',
      'nome_utente': 'Nome utente',
      'registrato_il': 'Registrato il',
      'ultimo_accesso': 'Ultimo accesso',
      'modifica': 'Modifica',
      'salva': 'Salva',
      'salvato': 'Salvato',
      'elimina': 'Elimina',
      'cambia_password': 'Cambia password',
      'password_attuale': 'Password attuale',
      'password_nuova': 'Nuova password',
      'password_conferma': 'Ripeti la nuova password',
      'password_regola': 'Almeno 8 caratteri, diversa da quella attuale.',
      'password_cambiata': 'Password cambiata',
      'scegli_foto': 'Scegli una foto',
      'scatta_foto': 'Scatta una foto',
      'togli_foto': 'Togli la foto',
      'foto_non_caricata': 'Foto non caricata, riprova',
      'elimina_account': 'Elimina account',
      'elimina_account_testo': "L'account viene eliminato subito: cancelliamo nome, email, telefono, password e carte salvate e rubrica, e non potrai più entrare. Restano le spedizioni, le fatture e i dati dell'azienda che la legge ci obbliga a conservare. Scrivi la password per confermare.",
      'indirizzo_operativo': 'Indirizzo operativo',
      'ritiro_abituale': 'Ritiro',
      'dati_fiscali': 'Dati fiscali',
      'dati_fiscali_dal_sito': 'Sede legale, PEC e SDI si modificano dal sito; partita IVA, codice fiscale ed EORI li cambia il nostro ufficio.',
      'eori_attivo': 'Attivo',
      'eori_non_attivo': 'Non attivo',
      'sede_legale': 'Sede legale',
      'partita_iva': 'Partita IVA',
      'codice_fiscale': 'Codice fiscale',
      'condizioni': 'Condizioni',
      'termini_pagamento': 'Termini di pagamento',
      'assicurazione': 'Assicurazione',
      'contrassegno': 'Contrassegno',
      'minimo': 'minimo',
      'supplemento_residenziale': 'Residenziale',
      'supplemento_carburante': 'Carburante',
      'rubrica': 'Rubrica',
      'apri_rubrica': 'Apri la rubrica',
      'nuovo_contatto': 'Nuovo contatto',
      'contatto': 'Contatto',
      'conferma_elimina_contatto': 'Vuoi eliminare questo contatto dalla rubrica?',
      'conferma_elimina_bozza': 'Vuoi eliminare questa bozza?',
      'referente': 'Referente',
      'indirizzo_2': 'Altre informazioni sull\'indirizzo',
      'prov': 'Prov.',
      'mattino': 'Mattino',
      'pomeriggio': 'Pomeriggio',
      'dalle': 'dalle',
      'lingua': 'Lingua',
      'lingua_it': 'Italiano',
      'lingua_en': 'English',
      'lingua_es': 'Español',
      'lingua_fr': 'Français',
      'lingua_de': 'Deutsch',
      'home': 'Home',
      'spedizioni': 'Spedizioni',
      'aspetto': 'Aspetto',
      'tema_automatico': 'Automatico',
      'tema_chiaro': 'Chiaro',
      'tema_scuro': 'Scuro',
      'ciao_accesso': 'Ciao',
      'non_apribile': 'Impossibile aprire, riprova',
      // Nota 373 V37: password dimenticata
      'password_dimenticata': 'Password dimenticata?',
      // Nota 373 V41: accedi con Google
      'accedi_google': "Accedi con Google",
      'oppure': "oppure",
      'collega_titolo': "Collega il tuo account",
      'collega_spiegazione': "Questo account Google non è ancora collegato a Doc's & Parcels. Scrivi una sola volta email (o nome utente) e password del tuo account: le prossime volte entrerai con Google.",
      'collega_conferma': "Collega ed entra",
      'google_non_disponibile': "Accesso con Google non disponibile su questo telefono",
      'errore_google_non_valido': "Accesso con Google non riuscito, riprova",
      'errore_da_collegare': "Collega il tuo account",
      // Nota 373 V43: accedi con Apple
      'accedi_apple': "Accedi con Apple",
      'apple_non_disponibile': "Accesso con Apple non disponibile su questo telefono",
      'errore_apple_non_valido': "Accesso con Apple non riuscito, riprova",
      'collega_spiegazione_apple': "Questo ID Apple non è ancora collegato a Doc's & Parcels (succede anche se hai scelto di nascondere la tua email). Scrivi una sola volta email (o nome utente) e password del tuo account: le prossime volte entrerai con Apple.",
      'elimina_account_testo_apple': "L'account viene eliminato subito: cancelliamo nome, email, telefono e carte salvate e rubrica, togliamo il collegamento con il tuo ID Apple e non potrai più entrare. Restano le spedizioni, le fatture e i dati dell'azienda che la legge ci obbliga a conservare. Per confermare ti chiediamo di nuovo l'accesso con Apple.",
      'elimina_account_testo_google': "L'account viene eliminato subito: cancelliamo nome, email, telefono e carte salvate e rubrica, e non potrai più entrare. Restano le spedizioni, le fatture e i dati dell'azienda che la legge ci obbliga a conservare. Per confermare ti chiediamo di nuovo l'accesso con Google.",
      'recupero_titolo': 'Password dimenticata',
      'recupero_spiegazione': 'Scrivi la email del tuo account: ti mandiamo un link per scegliere una nuova password.',
      'recupero_email': 'email',
      'recupero_invia': 'Mandami il link',
      'recupero_inviato': "Se l'email è registrata ti abbiamo scritto: il link vale 1 ora. Controlla anche la posta indesiderata.",
      'recupero_torna': "Torna all'accesso",
      'recupero_email_non_valida': 'Scrivi una email valida',
      'errore_credenziali_errate': 'email o password non corretti',
      'errore_dati_mancanti': 'Scrivi email o nome utente e password',
      'errore_account_non_attivo': "L'account non è attivo",
      'errore_solo_clienti': "L'app per ora è solo per i clienti",
      'errore_app_senza_area_staff': "Questa versione dell'app è solo per i clienti. Per entrare come operatore o admin serve l'app con l'area dello staff.",
      'errore_app_disattivata': "L'app non è attiva per il tuo account. Il sito funziona come sempre: per riattivarla contatta Doc's & Parcels.",
      'errore_genera_non_permesso': "Dall'app non puoi generare spedizioni",
      'errore_troppe_richieste': 'Troppi tentativi, riprova tra qualche minuto',
      'errore_chiave_non_valida': 'Accesso scaduto: entra di nuovo',
      'errore_servizio_non_disponibile': 'Servizio non disponibile, riprova',
      'errore_rete': 'Nessuna connessione: controlla internet e riprova',
      'profilo': 'Profilo', // nota 434 V20
      'fatture_da_pagare_titolo': 'Fatture da pagare', // nota 434 V20
      'ingresso_titolo': 'Spedizioni in Italia e nel mondo', // nota 434 V20
      'ingresso_sotto': 'Preventivo in pochi secondi e tracciamento delle tue spedizioni.', // nota 434 V20
      'awb_o_mos': 'AWB o MOS', // nota 434 V20
      'preventivo_sotto': 'Il prezzo in pochi secondi', // nota 434 V20
      'registrati_sotto': 'Prezzi riservati, rubrica, fatture e storico', // nota 434 V20
      'accedi_o_crea': 'Accedi o crea il tuo account', // nota 434 V20
      'accedi_email': 'Accedi con email e password', // nota 434 V20
      'menu_preventivo': 'Preventivo', // nota 434 V20
      'servizi_disponibili': 'Servizi disponibili', // nota 434 V20
      'consegna_giorni': 'Consegna in {n} giorni lavorativi', // nota 434 V20
      'consegna_giorno': 'Consegna in 1 giorno lavorativo', // nota 434 V20
      'valore_assicurato': 'Valore assicurato', // nota 434 V20
      'iva': 'IVA', // nota 434 V20
      'tocca_tariffa': 'Tocca un servizio per sceglierlo', // nota 434 V20
      'nuovo_preventivo': 'Nuovo preventivo', // nota 434 V20
      'dati_password': 'Dati e password', // nota 434 V21
      'aspetto_lingua': 'Aspetto e lingua', // nota 434 V21
      'tema': 'Tema', // nota 434 V21
      'scegli_notifiche': 'Notifiche sul telefono', // nota 434 V21
      'notifiche_telefono': 'Ricevi le notifiche', // nota 434 V21
      'notifiche_telefono_testo': 'Spedizioni, ritiri, credito e fatture su questo telefono', // nota 434 V21
      'notif_tabella_sotto': 'Scegli cosa ricevere per email e cosa nella campanella del sito e nell\'app', // nota 567 V3
      'notif_per_email': 'email',
      'notif_nel_programma': 'Programma/App',
      'notif_riga_generazione': 'Generazione',
      'notif_riga_generazione_testo': 'quando la spedizione è generata',
      'notif_riga_partita': 'Partita',
      'notif_riga_partita_testo': 'quando la spedizione parte',
      'notif_riga_consegnata': 'Consegnata',
      'notif_riga_consegnata_testo': 'quando la spedizione è consegnata',
      'notif_riga_alert': 'Alert',
      'notif_riga_alert_testo': 'problemi e spedizioni da seguire',
      'notif_riga_assistenza': 'Assistenza',
      'notif_riga_assistenza_testo': 'quando serve il tuo intervento',
      'privacy': 'Privacy', // nota 434 V21
      'condizioni_trasporto': 'Condizioni generali di trasporto', // nota 434 V21
      'scegli_documenti_merce': 'Scegli «Documenti» o «Merce»', // nota 434 V21
      'envelope_unico': 'Non puoi spedire due Envelope o un Envelope con altro imballaggio. Per più colli scegli Busta.', // nota 434 V21
      'punti_ordinati': 'Ordinati per distanza dalla posizione scelta', // nota 434 V21
      'info_home_point': "Il corriere ritira al tuo indirizzo e lo consegna in un centro autorizzato.", // nota 464 V2
      'info_point_home': "Porti il pacco in un centro autorizzato e il corriere lo consegna all'indirizzo del destinatario.", // nota 464 V2
      'info_point_point': "Porti il pacco in un centro autorizzato e il destinatario lo ritira in un centro autorizzato.", // nota 464 V2
      'vedi_punti_vicini': 'Dove posso lasciare il pacco?', // nota 434 V21
      'punti_vicini': 'Punti del corriere vicino a te', // nota 434 V21
      'punti_vicini_nota': 'Solo un aiuto: puoi lasciarlo in qualsiasi punto del corriere.', // nota 434 V21
      'aggiorna_contatto': 'Aggiorna contatto', // nota 434 V21
      'contatto_aggiornato': 'Contatto aggiornato in rubrica', // nota 434 V21
      'email_telefono_obbligatori': 'email e telefono sono obbligatori', // nota 434 V21
      'email_obbligatoria': "L'email è obbligatoria", // nota 434 V50 V56
      'prezzo_azienda_privato': 'Il prezzo può cambiare fra azienda e privato', // nota 434 V22
      'corriere_non_deciso': 'Il corriere di questo servizio viene scelto quando generiamo la spedizione: i punti dove lasciarlo li vedrai dopo.', // nota 434 V22
      'attenzione': "Attenzione", // nota 434 V26
      'ritiro_ups_a_pagamento': "Attenzione: con UPS il ritiro è a pagamento. Sei sicuro di voler procedere?", // nota 434 V26
      'es_ritiro_ko': "Ritiro non prenotato presso il corriere", // nota 434 V26
      'spedisci_ora': "Spedisci ora", // nota 434 V28
      'spedisci_ora_sotto': "Anche senza account, paghi con la carta", // nota 434 V28
      'ospite_titolo': "Spedisci", // nota 434 V28
      'facoltativo': "facoltativo", // nota 434 V28
      'contenuto_cosa': "Cosa c'è dentro", // nota 434 V28
      'ritiro_domicilio': "Vuoi il ritiro a domicilio?", // nota 434 V28
      'colli': "Colli", // nota 434 V28
      'intestata_a': "Intestata a", // nota 460
      'spedizioni_della_fattura': "Spedizioni della fattura", // nota 460
      'una_spedizione': "1 spedizione", // nota 460
      'n_spedizioni': "{n} spedizioni", // nota 460
      'i_tuoi_dati': "I tuoi dati", // nota 434 V28
      'i_tuoi_dati_testo': "Per la ricevuta o la fattura. email e telefono sono quelli del mittente.", // nota 434 V28
      'codice_sdi': "Codice SDI", // nota 434 V28
      'accetto_privacy': "Ho letto e accetto l'informativa privacy", // nota 434 V28
      'accetto_condizioni': "Ho letto e accetto le condizioni generali di trasporto", // nota 434 V28
      'dichiaro_contenuto': "Dichiaro che il contenuto è quello scritto e che non spedisco merci vietate", // nota 434 V28
      'leggi': "Leggi", // nota 434 V28
      'paga_con_carta': "Paga con carta", // nota 434 V28
      'ospite_solo_carta': "Senza account si paga solo con la carta. La spedizione parte dopo il pagamento.", // nota 434 V28
      'ospite_pagata': "Pagamento riuscito. La spedizione {n} è in lavorazione: ti mandiamo l'etichetta per email appena è pronta.", // nota 434 V28
      'ospite_non_pagata': "Pagamento non completato: la spedizione non parte. Puoi riprovare.", // nota 434 V28
      'proponi_account': "Vuoi salvare i tuoi dati per la prossima volta? Crea l'account: non è obbligatorio.", // nota 434 V28
      'crea_account': "Crea l'account", // nota 434 V28
      'no_grazie': "No, grazie", // nota 434 V28
      'scegli_come_creare_account': "Scegli qui sotto come creare l'account: Google, Apple o email", // nota 434 V28
      'ospite_fuori_ue': "Senza account fuori dall'Unione Europea si spediscono solo documenti: per la merce servono i dati per la dogana, registrati o entra.", // nota 434 V28
      'completa_dati_titolo': "Completa i tuoi dati", // nota 434 V28
      'completa_dati_testo': "È il tuo primo accesso: i dati qui sotto sono facoltativi. Dopo l'invio l'account resta in attesa di approvazione; intanto puoi spedire senza account.", // nota 434 V50 V56
      'errore_in_attesa_approvazione': "Il tuo account è in attesa di approvazione. Intanto puoi spedire senza account", // nota 434 V28
      'gia_cliente_domanda': "Sei già cliente?", // nota 478 V3
      'gia_cliente_testo': "Non troviamo un cliente con l'email di questo account. Se sei già cliente, collega il tuo account con email e password; se sei nuovo, prepariamo la tua richiesta di accesso.", // nota 478 V3
      'gia_cliente_testo_apple': "Hai scelto di nascondere la tua email ad Apple, quindi non possiamo riconoscerti. Se sei già cliente, collega il tuo account con email e password; se sei nuovo, prepariamo la tua richiesta di accesso.", // nota 478 V3
      'gia_cliente_si': "Sì, collega", // nota 478 V3
      'gia_cliente_no': "No, sono nuovo", // nota 478 V3
      'proposta_collega': "Vuoi entrare con un tocco le prossime volte? Collega il tuo account Google o Apple.", // nota 478 V3
      'proposta_collega_google': "Vuoi entrare con un tocco le prossime volte? Collega il tuo account Google.", // nota 478 V3
      'collega_google': "Collega Google", // nota 478 V3
      'collega_apple': "Collega Apple", // nota 478 V3
      'collegamento_fatto': "Fatto: le prossime volte puoi entrare con un tocco", // nota 478 V3
      'errore_gia_collegato': "Questo account è già collegato a un altro cliente", // nota 478 V3
      'errore_gia_in_attesa': "La tua richiesta è già in attesa di approvazione", // nota 478 V3
      'inquadra_codice': "Inquadra il codice", // nota 434 V28
      'inquadra_codice_testo': "Inquadra il QR di Doc's & Parcels o il codice a barre dell'etichetta del corriere", // nota 434 V28
      'fotocamera_negata': "Per leggere il codice consenti l'uso della fotocamera nelle impostazioni del telefono", // nota 434 V28
      'prenota_nuovo_ritiro': "Prenota un nuovo ritiro", // nota 434 V29
      'i_tuoi_ritiri': "I tuoi ritiri", // nota 434 V29
      'copertura_solo_fuori_ue': "Solo per le spedizioni fuori dall'Unione Europea", // nota 434 V29
      // nota 434 V50 V35: preventivo e nuova spedizione
      'peso_kg_breve': 'Peso kg',
      'lung_cm': 'Lung. cm',
      'larg_cm': 'Larg. cm',
      'alt_cm': 'Alt. cm',
      // nota 643: misura della scatola con la fotocamera
      'misura': "Misura",
      'misura_titolo': "Misura la scatola",
      'misura_fotocamera': "Per misurare consenti l'uso della fotocamera nelle impostazioni del telefono, oppure scrivi le misure", // nota 658
      'misura_passo1': "Punta il mirino su un angolo in basso, dove la scatola tocca il piano, e tocca +",
      'misura_passo2': "Segui il bordo in basso fino all'angolo vicino e tocca +",
      'misura_passo3': "Gira l'angolo: segui l'altro bordo in basso fino in fondo e tocca +",
      'misura_passo4': "Ora sali lungo lo spigolo fino in cima e tocca +",
      'misura_vicino': "Sei troppo vicino: allontana un po' il telefono",
      'misura_lontano': "Sei troppo lontano: avvicinati alla scatola",
      'misura_dall_alto': "Guarda la scatola un po' più dall'alto",
      'misura_di_lato': "Per l'altezza guarda la scatola di lato, non da sopra",
      'misura_spigolo': "Punta lo spigolo che sale dall'ultimo angolo",
      'misura_squadra': "Segui il bordo che parte a squadra dall'ultimo angolo",
      'misura_spostati': "Sposta il mirino fino all'angolo successivo",
      'misura_non_riesco': "Qui non riesco a misurare: prova con più luce, o scrivi le misure a mano",
      'misura_non_supportata': "Questo telefono non può misurare con la fotocamera: scrivi le misure a mano",
      'misura_segna': "Segna l'angolo",
      'misura_indietro': "Togli l'ultimo angolo",
      'misura_scrivi': "Scrivi le misure",
      'misura_torna': "Fotocamera",
      'misura_muovi': "Muovi piano il telefono intorno alla scatola",
      'misura_trovate': "Misure trovate",
      'misura_lunghezza': "Lunghezza",
      'misura_larghezza': "Larghezza",
      'misura_altezza': "Altezza",
      'misura_usa': "Usa queste misure",
      'misura_rifai': "Rifai",
      'misura_correggi': "Controlla le misure: da 1 a 400 cm",
      'misura_installa': "Installa il servizio per la realtà aumentata e torna qui",
      'misura_non_riuscita': "La misura non è riuscita su questo telefono. Scrivi le misure a mano",
      'tariffa': 'Tariffa',
      'spedizione_senza_ritiro': 'Spedizione generata senza ritiro',
      'spedizione_numero': 'Spedizione {n}',
      'peso_e_misure': "Peso e misure", // nota 434 V29
      'dogana_titolo': "Dogana", // nota 434 V29
      'dogana_spiegazione': "Fuori dall'Unione Europea la merce va dichiarata: con questi dati prepariamo la fattura proforma per la dogana.", // nota 434 V29
      'dogana_motivo': "Motivo dell'esportazione", // nota 434 V29
      'dogana_articolo': "Articolo", // nota 434 V29
      'dogana_togli_articolo': "Togli articolo", // nota 434 V29
      'dogana_descrizione': "Descrizione dell'articolo", // nota 434 V29
      'dogana_quantita': "Quantità", // nota 434 V29
      'dogana_valore_unitario': "Valore unitario €", // nota 434 V29
      'dogana_hs': "Codice HS", // nota 434 V29
      'dogana_origine': "Paese d'origine", // nota 434 V29
      'dogana_aggiungi_articolo': "Aggiungi articolo", // nota 434 V29
      'dogana_totale': "Valore totale", // nota 434 V29
      'registrazione_testo': "Per registrarti basta l'email: gli altri dati sono facoltativi. Esaminiamo la richiesta e ti scriviamo appena l'account è attivo. Intanto puoi spedire con «Spedisci ora».", // nota 434 V50 V56
      'prima_documenti_o_merce': "Prima scegli Documenti o Merce", // nota 434 V31
      'errore_generico': 'Qualcosa non è andato, riprova',
    },
    'en': {
      'contatti': 'Contacts', // 24.11.26
      'notifiche': 'Notifications', // nota 392 V2
      'segna_tutte_lette': 'Mark all as read',
      'tastiera_fine': 'Done',
      'nessuna_notifica': 'No notifications',
      'x_di_y': '{x} of {y}', // nota 550
      'spedisci_a_contatto': 'Ship to this address',
      'ricevi_da_contatto': 'Receive from this address', // nota 434 V50 V35
      'account_sezione': 'Account', // nota 434 V50 V35
      'codice_iva': 'VAT code', // nota 434 V50 V35
      'stato_bozza': 'Draft', // nota 390
      'domanda_biometria': 'Do you want to use Face ID or your fingerprint to sign in next time?',
      'motivo_sblocco': "Unlock to open Doc's & Parcels",
      'sblocco_titolo': 'Verification required',
      'sblocco_suggerimento': 'Confirm your identity',
      'annulla': 'Cancel',
      // Nota 538 V2: assistenza remota nell'app
      'assistenza_remota': 'Remote support',
      'assistenza_richiedi': 'Request remote support',
      'assistenza_detta': 'Read this code to the operator on the phone: they will be able to see your app to help you.',
      'assistenza_chiede': '{operatore} asks to see your app to help you. If you are on the phone with them, read them this code.',
      'assistenza_solo_app': 'They will only see this app, never the others. Passwords and card details stay hidden.',
      'assistenza_rifiuta': 'Decline',
      'assistenza_in_corso': 'Support with {operatore}',
      'assistenza_non_riuscita': 'Could not request support, please try again',
      'sblocca': 'Unlock',
      'usa_password': 'Sign in with email and password',
      'email': 'email or username',
      'password': 'Password',
      'entra': 'Sign in',
      'esci': 'Sign out',
      'conferma_uscita': 'Do you want to sign out of the app on this phone?',
      'si': 'Yes',
      'no': 'No',
      'ciao': 'Hello',
      'codice_cliente': 'Customer code',
      'saldo': 'Available credit',
      'saldo_non_attivo': 'Prepaid credit not active',
      'aggiorna': 'Refresh',
      'nuova_spedizione': 'New shipment',
      // 23.11.26: scritte brevi delle voci della home
      'home_spedizione': 'Shipment',
      'home_spedisci': 'Ship', // nota 641 V2
      'home_calcola': 'Calculate',
      'lettera_vettura': 'Waybill',
      'peso_totale': 'Total weight',
      'peso_reale': 'Weight', // nota 434 V50 V41 V2
      'dimensioni': 'Dimensions',
      'peso_dimensioni': 'Weight and dimensions',
      'mittente': 'Sender',
      'destinatario': 'Recipient',
      'colli_titolo': 'Packages',
      'servizio': 'Service',
      'ritiro': 'Pickup',
      'riepilogo': 'Summary',
      'avanti': 'Next',
      'indietro': 'Back',
      'invia_richiesta': 'Send request',
      'scegli_da_rubrica': 'Choose from address book',
      'cerca_rubrica': 'Search address book',
      'rubrica_vuota': 'No contacts found',
      'salva_in_rubrica': 'Save to address book',
      'rubrica_non_salvata': 'Contact not saved to address book',
      'societa': 'Company',
      'nome': 'Name',
      'indirizzo': 'Address',
      'provincia': 'State',
      'telefono': 'Phone',
      'email_campo': 'email',
      'cap_citta_errore': 'The postcode {cap} does not match {citta}: please correct it',
      'provincia_non_riconosciuta': 'Province «{p}» not recognised: enter the 2-letter code (e.g. RM)',
      'cellulare_dest_non_valido': "The recipient's mobile number {numero} is not valid: please correct it to continue.",
      'cellulare_bordo_dest': "Invalid recipient's mobile number",
      'cellulare_mitt_non_valido': "The sender's mobile number {numero} is not valid: please correct it to continue.",
      'cellulare_bordo_mitt': "Invalid sender's mobile number",
      'cellulare_nove_cifre': 'Are you sure the mobile number has 9 digits? The number entered is {numero}.',
      'si_e_questo': "Yes, that's it",
      'no_correggo': "No, I'll correct it",
      'manca_civico': 'The house number is missing: add it after the street (or write snc if it does not exist)',
      'imballaggio': 'Packaging',
      'descrizione_contenuto': 'Content description',
      'destinatario_e': 'The recipient is',
      'azienda': 'A company',
      'privato': 'A private person',
      'fuori_ue_dal_sito': 'Goods shipped outside the European Union need customs data: please complete it from a computer',
      'scegli_servizio': 'Choose a service',
      'punto_partenza': 'Authorised drop-off centre', // nota 464 V7
      'punto_arrivo': 'Authorised delivery centre', // nota 464 V7
      'scegli_punto': 'Choose the point for this service',
      'etichetta_home_point': "Delivery to an authorised centre", // nota 461 V3
      'etichetta_domicilio': 'Home delivery', // nota 464 V7
      'etichetta_point_home': "Drop-off at an authorised centre", // nota 461 V3
      'etichetta_point_point': "Drop-off and delivery at an authorised centre", // nota 461 V3
      'togli_punto': "Remove the point", // nota 461 V3
      'cambia_punto': "Change", // nota 462 V2
      'profilo_sola_lettura': "Demo profile: you can look at it, but not change it.", // nota 532
      'punto_tolto_servizio': "The chosen point has been removed: this service delivers to the recipient's address.", // nota 510 V27
      'punto_non_valido': "The chosen point is no longer available with this service or with the new details: choose another one.", // nota 461 V3
      'servizio_preventivo_non_disponibile': "The service chosen in the quote is not available with these details: choose another service.", // nota 530
      'prezzo_ricalcolato': "The price has been recalculated with your choices: check the total and tap Send again.", // nota 530
      'nessun_punto': 'No points available for this service',
      'data_spedizione': 'Shipping date',
      'vuoi_ritiro': 'Do you want us to pick it up?',
      'senza_ritiro_testo': 'You will take the parcel to the courier or to the chosen point',
      'avviso_ore_11': 'Requests after 11 am move to the next working day', // nota 436 V2
      'porta_al_punto': 'You will take the parcel to the authorised drop-off centre:', // nota 464 V7
      'scegli_ritiro': 'Choose whether you want a pickup',
      'giorno_ritiro': 'Pickup day',
      'limite_ritiro': 'The pickup can be booked up to 4 working days ahead',
      'mattino_dalle': 'Morning from',
      'pomeriggio_dalle': 'Afternoon from',
      'alle': 'To',
      'pronti_dalle': 'Ready from',
      'punto_ritiro': 'Pickup point',
      'note_ritiro': 'Pickup notes',
      // nota 434 V50 V35: fatture e ritiri
      'ritiri_presso': 'Pickup at',
      'ritiri_peso_totale': 'Total weight',
      'ritiri_peso_dimensioni': 'Weight and dimensions',
      'fatture_imponibile': 'Taxable amount',
      'fatture_non_imponibile': 'Not taxable', // nota 434 V50 V46
      'fatture_scarica_pdf': 'Download PDF',
      'fatture_pagamento': 'Payment',
      'totale': 'Total',
      'come_paghi': 'Payment',
      'paga_credito': 'Credit',
      'credito_residuo': 'Available credit',
      'paga_carta': 'Card',
      'paga_bonifico': 'Bank transfer',
      'scegli_pagamento': 'Choose how to pay',
      'spedizione_inviata': 'Request sent: shipment {n}',
      'pagamento_carta': 'Card payment',
      'pagamento_riuscito': 'Payment successful: shipment {n} sent',
      'pagamento_non_riuscito': 'Payment failed',
      'pagamento_non_completato': 'Payment not completed',
      'pagamento_riprova_testo': 'The shipment is waiting for payment. You can try again now or go back to the draft and pay later.',
      'riprova': 'Try again',
      'torna_alla_bozza': 'Back to draft',
      'pagamento_annullato_bozza': 'The shipment is back among your drafts: you can also find it in the customer area of the website',
      'bonifico_testo': 'To complete the payment make a bank transfer with these details:',
      'banca': 'Bank',
      'intestato_a': 'Account holder',
      'importo': 'Amount',
      'causale': 'Reference',
      'copia': 'Copy',
      'ok': 'Ok',
      'preventivo_veloce': 'Quote',
      'partenza': 'From',
      'arrivo': 'To',
      'nazione': 'Country',
      'cap': 'Postcode',
      'citta': 'City',
      'cerca_nazione': 'Search country',
      'nessuna_nazione': 'No country found',
      'documenti': 'Documents',
      'in_lavorazione': 'Processing',
      'in_richiesta': 'Requested', // nota 652: come il sito
      'merce': 'Goods',
      'collo': 'Package',
      'peso_kg': 'Weight (kg)',
      'lunghezza_cm': 'Length',
      'larghezza_cm': 'Width',
      'altezza_cm': 'Height',
      'aggiungi_collo': 'Add package',
      'togli_collo': 'Remove package',
      'calcola': 'Calculate',
      'tariffe': 'Rates',
      'iva_inclusa': 'VAT incl.',
      'area_remota': 'Remote area', // nota 457 V3
      'picco_stagionale': 'Peak season surcharge', // nota 561
      'errore_campi_mancanti': 'Fill in the fields in red',
      'errore_nessuna_tariffa': 'No rates for this route',
      'errore_documenti_oltre_peso': 'Documents can weigh up to 2.5 kg: choose Goods',
      'le_mie_spedizioni': 'My shipments',
      'filtro_tutte': 'All',
      'filtro_transito': 'In transit',
      'filtro_consegnate': 'Delivered',
      'filtro_bozze': 'Drafts',
      'cerca_spedizione': 'Search by MOS, AWB, recipient or city',
      'filtro_data': 'Filter by date',
      'torna_su': 'Back to top',
      'togli_date': 'Clear dates',
      'nessuna_spedizione': 'No shipments',
      'da_completare_sul_sito': 'This shipment must be completed on the website, in the customer area.',
      'chiudi': 'Close',
      'spedizione_non_trovata': 'Shipment not found',
      'tracciamento': 'Tracking',
      'nessun_passaggio': 'No tracking events yet',
      'documenti_spedizione': 'Documents',
      'nessun_documento': 'No documents available',
      'doc_etichetta': 'Label',
      'doc_proforma': 'Proforma invoice',
      'doc_reso': 'QR code for the return',
      'doc_allegato': 'Attachment',
      'documento_non_disponibile': 'Document not available',
      'documento_non_apribile': 'The document cannot be opened on this phone',
      'solo_mittente': 'This shipment is paid by another customer: you see it as the sender, read only.',
      'invia_etichetta_mittente': 'Send label to sender',
      'invia_per_email': 'By email',
      'email_mittente': "sender's email",
      'invia': 'Send',
      'email_non_valida': 'Enter a valid email address',
      'etichetta_inviata': 'Label sent',
      'pagamenti_fatture': 'Invoices and payments',
      'da_pagare': 'To pay',
      'fatture': 'Invoices',
      'credito': 'Credit',
      'metodo_credito': 'With prepaid credit',
      'metodo_carta': 'By card',
      'metodo_bonifico': 'By bank transfer',
      'pagamento_ok': 'Payment successful',
      'paga_con_bonifico': 'Pay by bank transfer',
      'pagato_col_credito': 'Paid with prepaid credit',
      'paga_entro': 'Pay by',
      'paga': 'Pay',
      // nota 434 V7
      'calcola_preventivo': 'Get a quote',
      'traccia_spedizione': 'Track a shipment',
      'traccia_numero': 'AWB or MOS number',
      'traccia': 'Track',
      'traccia_non_trovata': 'No shipment with this number',
      'traccia_troppe_ricerche': 'Too many searches: try again in a few minutes',
      'traccia_numero_non_valido': 'Enter a valid AWB or MOS number',
      'traccia_corriere_non_risponde': 'The courier is not responding: the steps may not be up to date',
      'consegnata_il': 'Delivered on',
      'consegna_prevista': 'Expected delivery',
      'registrati_per_spedire': 'Sign up to ship',
      'accedi': 'Sign in',
      'prezzi_pubblici': 'Public price list: sign in with your account to see your prices.',
      'parola_elimina': 'delete',
      'elimina_scrivi_parola': 'Final confirmation: type «{parola}» to delete your account.',
      // nota 434 V6
      'non_hai_account': "Don't have an account?",
      'registrati': 'Sign up',
      'misure': 'Dimensions',
      'contenuto': 'Contents',
      'orari_ritiro': 'Pickup times',
      'orario_dalle_alle': 'The «from» time must be before the «to» time',
      'fuori_ue_avviso': "Destination outside the European Union: for goods we ask for the customs data together with the parcels", // nota 434 V29
      'copertura_documenti': 'Insure the documents', // nota 434 V29
      'assicurazione_costo': 'It costs {percentuale} of the value, minimum {minimo}. Leave empty if you do not want insurance.',
      'elim_conferma_riserva': 'Do you want to ask for this shipment to be deleted? The agency will confirm.',
      'elim_richiesta_inviata_riserva': 'Request sent: the agency will delete the shipment and let you know.',
      'stato_richiesta_elim': 'Deletion requested', // nota 652
      'copiato': 'Copied',
      'apri_mappa': 'Open the map',
      'fattura': 'Invoice',
      'scadenza': 'Due date',
      'filtro_fatture_tutte': 'All',
      'filtro_fatture_da_pagare': 'To pay',
      'filtro_fatture_pagate': 'Paid',
      'nessuna_fattura': 'No invoices',
      'nota_credito': 'Credit note',
      'fattura_pagata': 'Paid',
      'fattura_scaduta': 'Overdue',
      'fattura_da_pagare': 'To pay',
      'data': 'Date',
      'pagata_il': 'Paid on',
      'acconti': 'Deposits',
      'righe_fattura': 'Details',
      'apri_pdf': 'Open PDF',
      'ricarica_credito': 'Top up credit',
      'ricarica_minima': 'The minimum top-up is € 10.00',
      'ricarica_in_attesa': 'The top-up will appear in your credit as soon as our office records it.',
      'soglia_credito': 'Alert me below',
      'mov_ricarica': 'Top-up',
      'mov_storno': 'Reversal',
      'mov_impegno': 'Requested',
      'mov_spedizione': 'Shipment',
      'mov_addebito': 'Charge',
      'ricariche': 'Top-ups',
      'costo_spedizione': 'Shipping cost',
      'invia_etichetta': 'Send label',
      'invia_etichetta_testo': 'Choose how to send the label to print and attach to the parcel.',
      'whatsapp': 'WhatsApp',
      'numero_whatsapp': 'WhatsApp number',
      'apri_whatsapp': 'Open WhatsApp',
      // Nota 527: condividere il tracciamento
      'condividi': 'Share',
      'condividi_tracciamento_testo': 'Choose how to share the tracking: the message is already written and you choose who to send it to.',
      'numero_tracciamento': 'Tracking number',
      'segui_spedizione': 'Follow the shipment',
      'oggetto_tracciamento': 'Shipment tracking',
      'soglia_avviso': 'Alert threshold',
      'notifica_soglia': 'Threshold alert',
      'in_piu': 'more',
      'accesso_biometrico': 'Sign in with Face ID or fingerprint',
      'biometria_non_disponibile': 'Face ID or fingerprint are not set up on this phone: check the phone settings',
      'biometria_non_riuscita': 'Unlock failed',
      'spedisci': 'Ship',
      'doc_etichetta_breve': 'Label',
      'soglia_spiegazione': 'When your credit drops below this amount we send you an alert, so you can top it up in time.',
      'prenota_ritiro': 'Book a pickup',
      'ritiri': "Pickups",
      'nessun_ritiro': "No pickups",
      'vettore': "Carrier",
      'rit_prenotato': "Booked",
      'rit_da_prenotare': "Requested",
      'rit_annullato': "Cancelled",
      'ritiro_duplicato': "A pickup already exists at the same address for the same day.",
      'indirizzo_ritiro': 'Pickup address',
      'corriere_ritiro': 'Courier',
      'chiedi_ritiro': 'Request pickup',
      'ritiro_richiesto': 'Pickup request sent',
      'tipologia': 'Type',
      'formato_cap': 'Postcode format',
      'cap_non_trovato': 'Postcode not found for this city, please check it', // nota 725 V3 (avviso, non blocca)
      'cap_incompleto': 'Postcode incomplete, please check it', // nota 725 V3 (blocca)
      'formato_cap_assente': 'Format not available',
      'esempio': 'Example',
      'pulisci_campi': 'Clear fields',
      'inverti': 'Swap origin and destination',
      'ultime_spedizioni': 'Latest shipments',
      // nota 434 V50 V33: box e card della home
      'home_da': 'From',
      'home_a': 'To',
      'misure_sicuro': 'Are the dimensions right? This box has a volumetric weight of {kg} kg',
      'correggi': 'Edit',
      'prenotazione_ritiro': 'Booking',
      'stato': 'Status',
      'movimenti': 'Transactions',
      'nessun_movimento': 'No transactions',
      'il_mio_profilo': 'My profile',
      'il_mio_account': 'My account',
      'la_mia_scheda': 'My details',
      'cognome': 'Surname',
      'nome_utente': 'Username',
      'registrato_il': 'Registered on',
      'ultimo_accesso': 'Last sign-in',
      'modifica': 'Edit',
      'salva': 'Save',
      'salvato': 'Saved',
      'elimina': 'Delete',
      'cambia_password': 'Change password',
      'password_attuale': 'Current password',
      'password_nuova': 'New password',
      'password_conferma': 'Repeat the new password',
      'password_regola': 'At least 8 characters, different from the current one.',
      'password_cambiata': 'Password changed',
      'scegli_foto': 'Choose a photo',
      'scatta_foto': 'Take a photo',
      'togli_foto': 'Remove photo',
      'foto_non_caricata': 'Photo not uploaded, please try again',
      'elimina_account': 'Delete account',
      'elimina_account_testo': 'Your account is deleted immediately: we erase your name, email, phone, password and saved cards and address book, and you will no longer be able to sign in. Shipments, invoices and the company data we must keep by law remain. Enter your password to confirm.',
      'indirizzo_operativo': 'Operating address',
      'ritiro_abituale': 'Pickup',
      'dati_fiscali': 'Tax details',
      'dati_fiscali_dal_sito': 'Registered office, PEC and SDI can be changed on the website; VAT number, tax code and EORI are changed by our office.',
      'eori_attivo': 'Active',
      'eori_non_attivo': 'Not active',
      'sede_legale': 'Registered office',
      'partita_iva': 'VAT number',
      'codice_fiscale': 'Tax code',
      'condizioni': 'Terms',
      'termini_pagamento': 'Payment terms',
      'assicurazione': 'Insurance',
      'contrassegno': 'Cash on delivery',
      'minimo': 'minimum',
      'supplemento_residenziale': 'Residential',
      'supplemento_carburante': 'Fuel',
      'rubrica': 'Address book',
      'apri_rubrica': 'Open address book',
      'nuovo_contatto': 'New contact',
      'contatto': 'Contact',
      'conferma_elimina_contatto': 'Do you want to delete this contact from the address book?',
      'conferma_elimina_bozza': 'Do you want to delete this draft?',
      'referente': 'Contact person',
      'indirizzo_2': 'Additional address details',
      'prov': 'Prov.',
      'mattino': 'Morning',
      'pomeriggio': 'Afternoon',
      'dalle': 'from',
      'lingua': 'Language',
      'lingua_it': 'Italiano',
      'lingua_en': 'English',
      'lingua_es': 'Español',
      'lingua_fr': 'Français',
      'lingua_de': 'Deutsch',
      'home': 'Home',
      'spedizioni': 'Shipments',
      'aspetto': 'Appearance',
      'tema_automatico': 'Automatic',
      'tema_chiaro': 'Light',
      'tema_scuro': 'Dark',
      'ciao_accesso': 'Hi',
      'non_apribile': 'Unable to open, please try again',
      // Nota 373 V37: password dimenticata
      'password_dimenticata': 'Forgot your password?',
      // Nota 373 V41: accedi con Google
      'accedi_google': "Sign in with Google",
      'oppure': "or",
      'collega_titolo': "Link your account",
      'collega_spiegazione': "This Google account is not yet linked to Doc's & Parcels. Enter your account email (or username) and password just once: next time you will sign in with Google.",
      'collega_conferma': "Link and sign in",
      'google_non_disponibile': "Sign in with Google is not available on this phone",
      'errore_google_non_valido': "Sign in with Google failed, please try again",
      'errore_da_collegare': "Link your account",
      // Nota 373 V43: accedi con Apple
      'accedi_apple': "Sign in with Apple",
      'apple_non_disponibile': "Sign in with Apple is not available on this phone",
      'errore_apple_non_valido': "Sign in with Apple failed, please try again",
      'collega_spiegazione_apple': "This Apple ID is not yet linked to Doc's & Parcels (this also happens if you chose to hide your email). Enter your account email (or username) and password just once: next time you will sign in with Apple.",
      'elimina_account_testo_apple': 'Your account is deleted immediately: we erase your name, email, phone and saved cards and address book, remove the link to your Apple ID and you will no longer be able to sign in. Shipments, invoices and the company data we must keep by law remain. To confirm, we will ask you to sign in with Apple again.',
      'elimina_account_testo_google': 'Your account is deleted immediately: we erase your name, email, phone and saved cards and address book, and you will no longer be able to sign in. Shipments, invoices and the company data we must keep by law remain. To confirm, we will ask you to sign in with Google again.',
      'recupero_titolo': 'Forgot password',
      'recupero_spiegazione': 'Enter the email of your account: we will send you a link to choose a new password.',
      'recupero_email': 'email',
      'recupero_invia': 'Send me the link',
      'recupero_inviato': 'If the email is registered we have written to you: the link is valid for 1 hour. Please also check your spam folder.',
      'recupero_torna': 'Back to sign in',
      'recupero_email_non_valida': 'Enter a valid email',
      'errore_credenziali_errate': 'Incorrect email or password',
      'errore_dati_mancanti': 'Enter your email or username and password',
      'errore_account_non_attivo': 'The account is not active',
      'errore_solo_clienti': 'For now the app is for customers only',
      'errore_app_senza_area_staff': "This version of the app is for customers only. Staff members need the app with the staff area.",
      'errore_app_disattivata': "The app is not active for your account. The website works as usual: to turn it back on, contact Doc's & Parcels.",
      'errore_genera_non_permesso': 'You cannot generate shipments from the app',
      'errore_troppe_richieste': 'Too many attempts, try again in a few minutes',
      'errore_chiave_non_valida': 'Session expired: sign in again',
      'errore_servizio_non_disponibile': 'Service unavailable, try again',
      'errore_rete': 'No connection: check the internet and try again',
      'profilo': 'Profile', // nota 434 V20
      'fatture_da_pagare_titolo': 'Invoices to pay', // nota 434 V20
      'ingresso_titolo': 'Shipping in Italy and worldwide', // nota 434 V20
      'ingresso_sotto': 'A quote in seconds and tracking for your shipments.', // nota 434 V20
      'awb_o_mos': 'AWB or MOS', // nota 434 V20
      'preventivo_sotto': 'The price in seconds', // nota 434 V20
      'registrati_sotto': 'Reserved prices, address book, invoices and history', // nota 434 V20
      'accedi_o_crea': 'Sign in or create your account', // nota 434 V20
      'accedi_email': 'Sign in with email and password', // nota 434 V20
      'menu_preventivo': 'Quote', // nota 434 V20
      'servizi_disponibili': 'Available services', // nota 434 V20
      'consegna_giorni': 'Delivery in {n} working days', // nota 434 V20
      'consegna_giorno': 'Delivery in 1 working day', // nota 434 V20
      'valore_assicurato': 'Insured value', // nota 434 V20
      'iva': 'VAT', // nota 434 V20
      'tocca_tariffa': 'Tap a service to choose it', // nota 434 V20
      'nuovo_preventivo': 'New quote', // nota 434 V20
      'dati_password': 'Details and password', // nota 434 V21
      'aspetto_lingua': 'Appearance and language', // nota 434 V21
      'tema': 'Theme', // nota 434 V21
      'scegli_notifiche': 'Notifications on this phone', // nota 434 V21
      'notifiche_telefono': 'Receive notifications', // nota 434 V21
      'notifiche_telefono_testo': 'Shipments, pickups, credit and invoices on this phone', // nota 434 V21
      'notif_tabella_sotto': 'Choose what to receive by email and what in the bell on the website and in the app', // nota 567 V3
      'notif_per_email': 'email',
      'notif_nel_programma': 'Program/App',
      'notif_riga_generazione': 'Generation',
      'notif_riga_generazione_testo': 'when the shipment is generated',
      'notif_riga_partita': 'Dispatched',
      'notif_riga_partita_testo': 'when the shipment leaves',
      'notif_riga_consegnata': 'Delivered',
      'notif_riga_consegnata_testo': 'when the shipment is delivered',
      'notif_riga_alert': 'Alert',
      'notif_riga_alert_testo': 'problems and shipments to keep an eye on',
      'notif_riga_assistenza': 'Assistance',
      'notif_riga_assistenza_testo': 'when your action is needed',
      'privacy': 'Privacy', // nota 434 V21
      'condizioni_trasporto': 'General terms of carriage', // nota 434 V21
      'scegli_documenti_merce': 'Choose «Documents» or «Goods»', // nota 434 V21
      'envelope_unico': 'You cannot ship two Envelopes or an Envelope with other packaging. For more parcels choose Bag.', // nota 434 V21
      'punti_ordinati': 'Sorted by distance from the chosen location', // nota 434 V21
      'info_home_point': "The courier collects the parcel at your address and delivers it to an authorised centre.", // nota 464 V2
      'info_point_home': "You drop the parcel at an authorised centre and the courier delivers it to the recipient's address.", // nota 464 V2
      'info_point_point': "You drop the parcel at an authorised centre and the recipient collects it at an authorised centre.", // nota 464 V2
      'vedi_punti_vicini': 'Where can I drop off the parcel?', // nota 434 V21
      'punti_vicini': 'Courier points near you', // nota 434 V21
      'punti_vicini_nota': 'Just a help: you can drop it at any point of the courier.', // nota 434 V21
      'aggiorna_contatto': 'Update contact', // nota 434 V21
      'contatto_aggiornato': 'Contact updated in the address book', // nota 434 V21
      'email_telefono_obbligatori': 'email and phone are required', // nota 434 V21
      'email_obbligatoria': "email is required", // nota 434 V50 V56
      'prezzo_azienda_privato': 'The price may differ between business and private', // nota 434 V22
      'corriere_non_deciso': 'The courier for this service is chosen when we create the shipment: you will see the drop-off points afterwards.', // nota 434 V22
      'attenzione': "Please note", // nota 434 V26
      'ritiro_ups_a_pagamento': "Please note: with UPS the pickup is charged. Are you sure you want to proceed?", // nota 434 V26
      'es_ritiro_ko': "Pickup not booked with the carrier", // nota 434 V26
      'spedisci_ora': "Ship now", // nota 434 V28
      'spedisci_ora_sotto': "No account needed, pay by card", // nota 434 V28
      'ospite_titolo': "Ship", // nota 434 V28
      'facoltativo': "optional", // nota 434 V28
      'contenuto_cosa': "What is inside", // nota 434 V28
      'ritiro_domicilio': "Do you want a home pickup?", // nota 434 V28
      'colli': "Parcels", // nota 434 V28
      'intestata_a': "Billed to", // nota 460
      'spedizioni_della_fattura': "Shipments on this invoice", // nota 460
      'una_spedizione': "1 shipment", // nota 460
      'n_spedizioni': "{n} shipments", // nota 460
      'i_tuoi_dati': "Your details", // nota 434 V28
      'i_tuoi_dati_testo': "For the receipt or invoice. email and phone are the sender's.", // nota 434 V28
      'codice_sdi': "SDI code", // nota 434 V28
      'accetto_privacy': "I have read and accept the privacy policy", // nota 434 V28
      'accetto_condizioni': "I have read and accept the general terms of carriage", // nota 434 V28
      'dichiaro_contenuto': "I declare that the contents are as described and that I am not shipping prohibited items", // nota 434 V28
      'leggi': "Read", // nota 434 V28
      'paga_con_carta': "Pay by card", // nota 434 V28
      'ospite_solo_carta': "Without an account you can only pay by card. The shipment leaves after payment.", // nota 434 V28
      'ospite_pagata': "Payment successful. Shipment {n} is being processed: we will email you the label as soon as it is ready.", // nota 434 V28
      'ospite_non_pagata': "Payment not completed: the shipment will not leave. You can try again.", // nota 434 V28
      'proponi_account': "Want to save your details for next time? Create an account: it is optional.", // nota 434 V28
      'crea_account': "Create an account", // nota 434 V28
      'no_grazie': "No, thanks", // nota 434 V28
      'scegli_come_creare_account': "Choose below how to create your account: Google, Apple or email", // nota 434 V28
      'ospite_fuori_ue': "Without an account only documents can be shipped outside the European Union: goods need customs data, so register or sign in.", // nota 434 V28
      'completa_dati_titolo': "Complete your details", // nota 434 V28
      'completa_dati_testo': "This is your first sign-in: the details below are optional. After sending, your account waits for approval; meanwhile you can ship without an account.", // nota 434 V50 V56
      'errore_in_attesa_approvazione': "Your account is waiting for approval. Meanwhile you can ship without an account", // nota 434 V28
      'gia_cliente_domanda': "Are you already a customer?", // nota 478 V3
      'gia_cliente_testo': "We can't find a customer with this account's email. If you are already a customer, link your account with email and password; if you are new, we will prepare your access request.", // nota 478 V3
      'gia_cliente_testo_apple': "You chose to hide your email from Apple, so we can't recognise you. If you are already a customer, link your account with email and password; if you are new, we will prepare your access request.", // nota 478 V3
      'gia_cliente_si': "Yes, link", // nota 478 V3
      'gia_cliente_no': "No, I'm new", // nota 478 V3
      'proposta_collega': "Do you want to sign in with one tap next time? Link your Google or Apple account.", // nota 478 V3
      'proposta_collega_google': "Do you want to sign in with one tap next time? Link your Google account.", // nota 478 V3
      'collega_google': "Link Google", // nota 478 V3
      'collega_apple': "Link Apple", // nota 478 V3
      'collegamento_fatto': "Done: next time you can sign in with one tap", // nota 478 V3
      'errore_gia_collegato': "This account is already linked to another customer", // nota 478 V3
      'errore_gia_in_attesa': "Your request is already waiting for approval", // nota 478 V3
      'inquadra_codice': "Scan the code", // nota 434 V28
      'inquadra_codice_testo': "Point the camera at the Doc's & Parcels QR code or the barcode on the carrier label", // nota 434 V28
      'fotocamera_negata': "To scan the code, allow camera access in your phone settings", // nota 434 V28
      'prenota_nuovo_ritiro': "Book a new pickup", // nota 434 V29
      'i_tuoi_ritiri': "Your pickups", // nota 434 V29
      'copertura_solo_fuori_ue': "Only for shipments outside the European Union", // nota 434 V29
      // nota 434 V50 V35: preventivo e nuova spedizione
      'peso_kg_breve': 'Weight kg',
      'lung_cm': 'Len. cm',
      'larg_cm': 'Wid. cm',
      'alt_cm': 'Hei. cm',
      // nota 643: misura della scatola con la fotocamera
      'misura': "Measure",
      'misura_titolo': "Measure the box",
      'misura_fotocamera': "To measure, allow camera access in your phone settings, or enter the measurements", // nota 658
      'misura_passo1': "Aim at a bottom corner, where the box touches the surface, and tap +",
      'misura_passo2': "Follow the bottom edge to the next corner and tap +",
      'misura_passo3': "Turn the corner: follow the other bottom edge to its end and tap +",
      'misura_passo4': "Now go up the edge to the top and tap +",
      'misura_vicino': "You are too close: move the phone back a little",
      'misura_lontano': "You are too far: move closer to the box",
      'misura_dall_alto': "Look at the box from a little higher",
      'misura_di_lato': "For the height, look at the box from the side, not from above",
      'misura_spigolo': "Aim at the edge going up from the last corner",
      'misura_squadra': "Follow the edge at a right angle to the last one",
      'misura_spostati': "Move the pointer to the next corner",
      'misura_non_riesco': "I can't measure here: try with more light, or enter the measurements by hand",
      'misura_non_supportata': "This phone can't measure with the camera: enter the measurements by hand",
      'misura_segna': "Mark the corner",
      'misura_indietro': "Remove the last corner",
      'misura_scrivi': "Enter the measurements",
      'misura_torna': "Camera",
      'misura_muovi': "Move the phone slowly around the box",
      'misura_trovate': "Measurements found",
      'misura_lunghezza': "Length",
      'misura_larghezza': "Width",
      'misura_altezza': "Height",
      'misura_usa': "Use these measurements",
      'misura_rifai': "Redo",
      'misura_correggi': "Check the measurements: 1 to 400 cm",
      'misura_installa': "Install the augmented reality service and come back here",
      'misura_non_riuscita': "Measuring failed on this phone. Enter the measurements by hand",
      'tariffa': 'Rate',
      'spedizione_senza_ritiro': 'Shipment created without pickup',
      'spedizione_numero': 'Shipment {n}',
      'peso_e_misure': "Weight and size", // nota 434 V29
      'dogana_titolo': "Customs", // nota 434 V29
      'dogana_spiegazione': "Goods leaving the European Union must be declared: we use these details to prepare the pro forma invoice for customs.", // nota 434 V29
      'dogana_motivo': "Reason for export", // nota 434 V29
      'dogana_articolo': "Item", // nota 434 V29
      'dogana_togli_articolo': "Remove item", // nota 434 V29
      'dogana_descrizione': "Item description", // nota 434 V29
      'dogana_quantita': "Quantity", // nota 434 V29
      'dogana_valore_unitario': "Unit value €", // nota 434 V29
      'dogana_hs': "HS code", // nota 434 V29
      'dogana_origine': "Country of origin", // nota 434 V29
      'dogana_aggiungi_articolo': "Add item", // nota 434 V29
      'dogana_totale': "Total value", // nota 434 V29
      'registrazione_testo': "To sign up you only need your email: the other details are optional. We review the request and email you as soon as your account is active. Meanwhile you can ship with «Ship now».", // nota 434 V50 V56
      'prima_documenti_o_merce': "First choose Documents or Goods", // nota 434 V31
      'errore_generico': 'Something went wrong, try again',
    },
    'es': {
      'contatti': 'Contactos', // 24.11.26
      'notifiche': 'Notificaciones', // nota 392 V2
      'segna_tutte_lette': 'Marcar todas como leídas',
      'tastiera_fine': 'Listo',
      'nessuna_notifica': 'Ninguna notificación',
      'x_di_y': '{x} de {y}', // nota 550
      'spedisci_a_contatto': 'Enviar a esta dirección',
      'ricevi_da_contatto': 'Recibir desde esta dirección', // nota 434 V50 V35
      'account_sezione': 'Cuenta', // nota 434 V50 V35
      'codice_iva': 'Código IVA', // nota 434 V50 V35
      'stato_bozza': 'Borrador', // nota 390
      'domanda_biometria': '¿Quieres usar Face ID o la huella para entrar las próximas veces?',
      'motivo_sblocco': "Desbloquea para entrar en Doc's & Parcels",
      'sblocco_titolo': 'Verificación necesaria',
      'sblocco_suggerimento': 'Confirma tu identidad',
      'annulla': 'Cancelar',
      // Nota 538 V2: assistenza remota nell'app
      'assistenza_remota': 'Asistencia remota',
      'assistenza_richiedi': 'Solicitar asistencia remota',
      'assistenza_detta': 'Dicta este código al operador por teléfono: podrá ver tu app para ayudarte.',
      'assistenza_chiede': '{operatore} pide ver tu app para ayudarte. Si estás al teléfono con él, díctale este código.',
      'assistenza_solo_app': 'Solo verá esta app, nunca las demás. Contraseñas y datos de la tarjeta quedan ocultos.',
      'assistenza_rifiuta': 'Rechazar',
      'assistenza_in_corso': 'Asistencia con {operatore}',
      'assistenza_non_riuscita': 'No se pudo solicitar asistencia, inténtalo de nuevo',
      'sblocca': 'Desbloquear',
      'usa_password': 'Entrar con email y contraseña',
      'email': 'email o nombre de usuario',
      'password': 'Contraseña',
      'entra': 'Entrar',
      'esci': 'Salir',
      'conferma_uscita': '¿Quieres salir de la app en este teléfono?',
      'si': 'Sí',
      'no': 'No',
      'ciao': 'Hola',
      'codice_cliente': 'Código de cliente',
      'saldo': 'Crédito disponible',
      'saldo_non_attivo': 'Crédito prepago no activo',
      'aggiorna': 'Actualizar',
      'nuova_spedizione': 'Nuevo envío',
      // 23.11.26: scritte brevi delle voci della home
      'home_spedizione': 'Envío',
      'home_spedisci': 'Enviar', // nota 641 V2
      'home_calcola': 'Calcular',
      'lettera_vettura': 'Carta de porte',
      'peso_totale': 'Peso total',
      'peso_reale': 'Peso', // nota 434 V50 V41 V2
      'dimensioni': 'Dimensiones',
      'peso_dimensioni': 'Peso y dimensiones',
      'mittente': 'Remitente',
      'destinatario': 'Destinatario',
      'colli_titolo': 'Bultos',
      'servizio': 'Servicio',
      'ritiro': 'Recogida',
      'riepilogo': 'Resumen',
      'avanti': 'Siguiente',
      'indietro': 'Atrás',
      'invia_richiesta': 'Enviar solicitud',
      'scegli_da_rubrica': 'Elegir de la agenda',
      'cerca_rubrica': 'Buscar en la agenda',
      'rubrica_vuota': 'Ningún contacto encontrado',
      'salva_in_rubrica': 'Guardar en la agenda',
      'rubrica_non_salvata': 'Contacto no guardado en la agenda',
      'societa': 'Empresa',
      'nome': 'Nombre',
      'indirizzo': 'Dirección',
      'provincia': 'Prov.',
      'telefono': 'Teléfono',
      'email_campo': 'email',
      'cap_citta_errore': 'El código postal {cap} no corresponde a {citta}: corrígelo',
      'provincia_non_riconosciuta': 'Provincia «{p}» no reconocida: escribe la sigla de 2 letras (ej. RM)',
      'cellulare_dest_non_valido': 'El móvil del destinatario {numero} no es válido: corrígelo para continuar.',
      'cellulare_bordo_dest': 'Móvil del destinatario no válido',
      'cellulare_mitt_non_valido': 'El móvil del remitente {numero} no es válido: corrígelo para continuar.',
      'cellulare_bordo_mitt': 'Móvil del remitente no válido',
      'cellulare_nove_cifre': '¿Seguro que el móvil tiene 9 cifras? El número indicado es {numero}.',
      'si_e_questo': 'Sí, es este',
      'no_correggo': 'No, lo corrijo',
      'manca_civico': 'Falta el número: añádelo después de la calle (o escribe snc si no existe)',
      'imballaggio': 'Embalaje',
      'descrizione_contenuto': 'Descripción del contenido',
      'destinatario_e': 'El destinatario es',
      'azienda': 'Una empresa',
      'privato': 'Un particular',
      'fuori_ue_dal_sito': 'Los envíos de mercancía fuera de la Unión Europea necesitan los datos de aduana: complétalo desde el ordenador',
      'scegli_servizio': 'Elige un servicio',
      'punto_partenza': 'Centro autorizado de salida', // nota 464 V7
      'punto_arrivo': 'Centro autorizado de entrega', // nota 464 V7
      'scegli_punto': 'Elige el punto para este servicio',
      'etichetta_home_point': "Entrega en un centro autorizado", // nota 461 V3
      'etichetta_domicilio': 'Entrega a domicilio', // nota 464 V7
      'etichetta_point_home': "Salida desde un centro autorizado", // nota 461 V3
      'etichetta_point_point': "Salida y entrega en un centro autorizado", // nota 461 V3
      'togli_punto': "Quitar el punto", // nota 461 V3
      'cambia_punto': "Cambiar", // nota 462 V2
      'profilo_sola_lettura': "Perfil de demostración: puedes verlo, pero no modificarlo.", // nota 532
      'punto_tolto_servizio': "Se ha quitado el punto elegido: este servicio entrega en la dirección del destinatario.", // nota 510 V27
      'punto_non_valido': "El punto elegido ya no está disponible con este servicio o con los nuevos datos: elige otro.", // nota 461 V3
      'servizio_preventivo_non_disponibile': "El servicio elegido en el presupuesto no está disponible con estos datos: elige otro servicio.", // nota 530
      'prezzo_ricalcolato': "El precio se ha recalculado con tus elecciones: revisa el total y pulsa Enviar de nuevo.", // nota 530
      'nessun_punto': 'Ningún punto disponible para este servicio',
      'data_spedizione': 'Fecha del envío',
      'vuoi_ritiro': '¿Quieres que pasemos a recogerlo?',
      'senza_ritiro_testo': 'Llevarás el paquete al mensajero o al punto elegido',
      'avviso_ore_11': 'Las solicitudes después de las 11 pasan al siguiente día laborable', // nota 436 V2
      'porta_al_punto': 'Llevarás el paquete al centro autorizado de salida:', // nota 464 V7
      'scegli_ritiro': 'Elige si quieres la recogida',
      'giorno_ritiro': 'Día de recogida',
      'limite_ritiro': 'La recogida se puede reservar como máximo con 4 días laborables de antelación',
      'mattino_dalle': 'Mañana desde',
      'pomeriggio_dalle': 'Tarde desde',
      'alle': 'Hasta',
      'pronti_dalle': 'Listo desde',
      'punto_ritiro': 'Punto de recogida',
      'note_ritiro': 'Notas de recogida',
      // nota 434 V50 V35: fatture e ritiri
      'ritiri_presso': 'Recogida en',
      'ritiri_peso_totale': 'Peso total',
      'ritiri_peso_dimensioni': 'Peso y dimensiones',
      'fatture_imponibile': 'Base imponible',
      'fatture_non_imponibile': 'No imponible', // nota 434 V50 V46
      'fatture_scarica_pdf': 'Descargar PDF',
      'fatture_pagamento': 'Pago',
      'totale': 'Total',
      'come_paghi': 'Pago',
      'paga_credito': 'Crédito',
      'credito_residuo': 'Crédito disponible',
      'paga_carta': 'Tarjeta',
      'paga_bonifico': 'Transferencia',
      'scegli_pagamento': 'Elige cómo pagar',
      'spedizione_inviata': 'Solicitud enviada: envío {n}',
      'pagamento_carta': 'Pago con tarjeta',
      'pagamento_riuscito': 'Pago realizado: envío {n} enviado',
      'pagamento_non_riuscito': 'Pago no realizado',
      'pagamento_non_completato': 'Pago no completado',
      'pagamento_riprova_testo': 'El envío está pendiente de pago. Puedes reintentarlo ahora o volver al borrador y pagar más tarde.',
      'riprova': 'Reintentar',
      'torna_alla_bozza': 'Volver al borrador',
      'pagamento_annullato_bozza': 'El envío ha vuelto a los borradores: también lo encuentras en el área de cliente de la web',
      'bonifico_testo': 'Para completar el pago haz una transferencia con estos datos:',
      'banca': 'Banco',
      'intestato_a': 'Titular',
      'importo': 'Importe',
      'causale': 'Concepto',
      'copia': 'Copiar',
      'ok': 'Ok',
      'preventivo_veloce': 'Presupuesto',
      'partenza': 'Origen',
      'arrivo': 'Destino',
      'nazione': 'País',
      'cap': 'Código postal',
      'citta': 'Ciudad',
      'cerca_nazione': 'Busca el país',
      'nessuna_nazione': 'Ningún país encontrado',
      'documenti': 'Documentos',
      'in_lavorazione': 'En preparación',
      'in_richiesta': 'Solicitada', // nota 652: come il sito
      'merce': 'Mercancía',
      'collo': 'Bulto',
      'peso_kg': 'Peso (kg)',
      'lunghezza_cm': 'Largo',
      'larghezza_cm': 'Ancho',
      'altezza_cm': 'Alto',
      'aggiungi_collo': 'Añadir bulto',
      'togli_collo': 'Quitar bulto',
      'calcola': 'Calcular',
      'tariffe': 'Tarifas',
      'iva_inclusa': 'IVA incl.',
      'area_remota': 'Zona remota', // nota 457 V3
      'picco_stagionale': 'Temporada alta', // nota 561
      'errore_campi_mancanti': 'Completa los campos en rojo',
      'errore_nessuna_tariffa': 'No hay tarifas para este trayecto',
      'errore_documenti_oltre_peso': 'Los documentos pueden pesar como máximo 2,5 kg: elige Mercancía',
      'le_mie_spedizioni': 'Mis envíos',
      'filtro_tutte': 'Todos',
      'filtro_transito': 'En tránsito',
      'filtro_consegnate': 'Entregados',
      'filtro_bozze': 'Borradores',
      'cerca_spedizione': 'Busca por MOS, AWB, destinatario o ciudad',
      'filtro_data': 'Filtrar por fecha',
      'torna_su': 'Volver arriba',
      'togli_date': 'Quitar las fechas',
      'nessuna_spedizione': 'Ningún envío',
      'da_completare_sul_sito': 'Este envío se completa desde la web, en el área de clientes.',
      'chiudi': 'Cerrar',
      'spedizione_non_trovata': 'Envío no encontrado',
      'tracciamento': 'Seguimiento',
      'nessun_passaggio': 'Todavía no hay movimientos',
      'documenti_spedizione': 'Documentos',
      'nessun_documento': 'Ningún documento disponible',
      'doc_etichetta': 'Etiqueta',
      'doc_proforma': 'Factura proforma',
      'doc_reso': 'Código QR para la devolución',
      'doc_allegato': 'Adjunto',
      'documento_non_disponibile': 'Documento no disponible',
      'documento_non_apribile': 'El documento no se puede abrir en este teléfono',
      'solo_mittente': 'Este envío lo paga otro cliente: lo ves como remitente, solo lectura.',
      'invia_etichetta_mittente': 'Enviar etiqueta al remitente',
      'invia_per_email': 'Por email',
      'email_mittente': 'email del remitente',
      'invia': 'Enviar',
      'email_non_valida': 'Escribe una dirección de email válida',
      'etichetta_inviata': 'Etiqueta enviada',
      'pagamenti_fatture': 'Facturas y pagos',
      'da_pagare': 'Por pagar',
      'fatture': 'Facturas',
      'credito': 'Crédito',
      'metodo_credito': 'Con el crédito prepago',
      'metodo_carta': 'Con tarjeta',
      'metodo_bonifico': 'Por transferencia',
      'pagamento_ok': 'Pago realizado',
      'paga_con_bonifico': 'Pagar por transferencia',
      'pagato_col_credito': 'Pagado con el crédito prepago',
      'paga_entro': 'Paga antes del',
      'paga': 'Pagar',
      // nota 434 V7
      'calcola_preventivo': 'Calcula un presupuesto',
      'traccia_spedizione': 'Rastrea un envío',
      'traccia_numero': 'Número AWB o MOS',
      'traccia': 'Rastrear',
      'traccia_non_trovata': 'Ningún envío con este número',
      'traccia_troppe_ricerche': 'Demasiadas búsquedas: inténtalo de nuevo en unos minutos',
      'traccia_numero_non_valido': 'Escribe un número AWB o MOS válido',
      'traccia_corriere_non_risponde': 'El mensajero no responde: los pasos podrían no estar actualizados',
      'consegnata_il': 'Entregado el',
      'consegna_prevista': 'Entrega prevista',
      'registrati_per_spedire': 'Regístrate para enviar',
      'accedi': 'Entrar',
      'prezzi_pubblici': 'Precios de la tarifa pública: entrando con tu cuenta ves tus precios.',
      'parola_elimina': 'eliminar',
      'elimina_scrivi_parola': 'Última confirmación: escribe «{parola}» para eliminar tu cuenta.',
      // nota 434 V6
      'non_hai_account': '¿No tienes una cuenta?',
      'registrati': 'Regístrate',
      'misure': 'Medidas',
      'contenuto': 'Contenido',
      'orari_ritiro': 'Horarios de recogida',
      'orario_dalle_alle': 'La hora «desde» debe ser anterior a la hora «hasta»',
      'fuori_ue_avviso': "Destino fuera de la Unión Europea: para la mercancía te pedimos los datos de aduana junto con los bultos", // nota 434 V29
      'copertura_documenti': 'Asegura los documentos', // nota 434 V29
      'assicurazione_costo': 'Cuesta el {percentuale} del valor, mínimo {minimo}. Déjalo vacío si no quieres el seguro.',
      'elim_conferma_riserva': '¿Quieres pedir la eliminación de este envío? La agencia la confirmará.',
      'elim_richiesta_inviata_riserva': 'Solicitud enviada: la agencia eliminará el envío y te avisará.',
      'stato_richiesta_elim': 'Eliminación solicitada', // nota 652
      'copiato': 'Copiado',
      'apri_mappa': 'Abrir el mapa',
      'fattura': 'Factura',
      'scadenza': 'Vencimiento',
      'filtro_fatture_tutte': 'Todas',
      'filtro_fatture_da_pagare': 'Por pagar',
      'filtro_fatture_pagate': 'Pagadas',
      'nessuna_fattura': 'Ninguna factura',
      'nota_credito': 'Nota de crédito',
      'fattura_pagata': 'Pagada',
      'fattura_scaduta': 'Vencida',
      'fattura_da_pagare': 'Por pagar',
      'data': 'Fecha',
      'pagata_il': 'Pagada el',
      'acconti': 'Anticipos',
      'righe_fattura': 'Detalle',
      'apri_pdf': 'Abrir el PDF',
      'ricarica_credito': 'Recargar el crédito',
      'ricarica_minima': 'La recarga mínima es de € 10,00',
      'ricarica_in_attesa': 'La recarga aparecerá en el crédito en cuanto nuestra oficina la registre.',
      'soglia_credito': 'Avísame por debajo de',
      'mov_ricarica': 'Recarga',
      'mov_storno': 'Anulación',
      'mov_impegno': 'Solicitado',
      'mov_spedizione': 'Envío',
      'mov_addebito': 'Cargo',
      'ricariche': 'Recargas',
      'costo_spedizione': 'Coste del envío',
      'invia_etichetta': 'Enviar etiqueta',
      'invia_etichetta_testo': 'Elige cómo enviar la etiqueta para imprimir y pegar en el paquete.',
      'whatsapp': 'WhatsApp',
      'numero_whatsapp': 'Número de WhatsApp',
      'apri_whatsapp': 'Abrir WhatsApp',
      // Nota 527: condividere il tracciamento
      'condividi': 'Compartir',
      'condividi_tracciamento_testo': 'Elige cómo compartir el seguimiento: el mensaje ya está escrito y tú eliges a quién enviarlo.',
      'numero_tracciamento': 'Número de seguimiento',
      'segui_spedizione': 'Sigue el envío',
      'oggetto_tracciamento': 'Seguimiento del envío',
      'soglia_avviso': 'Umbral de aviso',
      'notifica_soglia': 'Aviso de umbral',
      'in_piu': 'más',
      'accesso_biometrico': 'Entrar con Face ID o huella',
      'biometria_non_disponibile': 'Face ID o huella no están activos en este teléfono: revisa los ajustes del teléfono',
      'biometria_non_riuscita': 'Desbloqueo fallido',
      'spedisci': 'Enviar',
      'doc_etichetta_breve': 'Etiqueta',
      'soglia_spiegazione': 'Cuando el crédito baja de este importe te enviamos un aviso, para que puedas recargarlo a tiempo.',
      'prenota_ritiro': 'Reservar recogida',
      'ritiri': "Recogidas",
      'nessun_ritiro': "Ninguna recogida",
      'vettore': "Transportista",
      'rit_prenotato': "Reservada",
      'rit_da_prenotare': "Solicitada",
      'rit_annullato': "Cancelada",
      'ritiro_duplicato': "Ya existe una recogida en la misma dirección para el mismo día.",
      'indirizzo_ritiro': 'Dirección de recogida',
      'corriere_ritiro': 'Mensajero',
      'chiedi_ritiro': 'Solicitar recogida',
      'ritiro_richiesto': 'Solicitud de recogida enviada',
      'tipologia': 'Tipo',
      'formato_cap': 'Formato del código postal',
      'cap_non_trovato': 'Código postal no encontrado para esta ciudad, revísalo', // nota 725 V3 (avviso, non blocca)
      'cap_incompleto': 'Código postal incompleto, revísalo', // nota 725 V3 (blocca)
      'formato_cap_assente': 'Formato no indicado',
      'esempio': 'Ejemplo',
      'pulisci_campi': 'Limpiar campos',
      'inverti': 'Invertir origen y destino',
      'ultime_spedizioni': 'Últimos envíos',
      // nota 434 V50 V33: box e card della home
      'home_da': 'De',
      'home_a': 'A',
      'misure_sicuro': '¿Las medidas son correctas? Esta caja tiene un peso volumétrico de {kg} kg',
      'correggi': 'Corregir',
      'prenotazione_ritiro': 'Reserva',
      'stato': 'Estado',
      'movimenti': 'Movimientos',
      'nessun_movimento': 'Ningún movimiento',
      'il_mio_profilo': 'Mi perfil',
      'il_mio_account': 'Mi cuenta',
      'la_mia_scheda': 'Mis datos',
      'cognome': 'Apellido',
      'nome_utente': 'Nombre de usuario',
      'registrato_il': 'Registrado el',
      'ultimo_accesso': 'Último acceso',
      'modifica': 'Modificar',
      'salva': 'Guardar',
      'salvato': 'Guardado',
      'elimina': 'Eliminar',
      'cambia_password': 'Cambiar contraseña',
      'password_attuale': 'Contraseña actual',
      'password_nuova': 'Nueva contraseña',
      'password_conferma': 'Repite la nueva contraseña',
      'password_regola': 'Al menos 8 caracteres, distinta de la actual.',
      'password_cambiata': 'Contraseña cambiada',
      'scegli_foto': 'Elige una foto',
      'scatta_foto': 'Haz una foto',
      'togli_foto': 'Quitar la foto',
      'foto_non_caricata': 'Foto no cargada, inténtalo de nuevo',
      'elimina_account': 'Eliminar cuenta',
      'elimina_account_testo': 'La cuenta se elimina enseguida: borramos nombre, email, teléfono, contraseña y tarjetas guardadas y agenda, y ya no podrás entrar. Se conservan los envíos, las facturas y los datos de la empresa que la ley nos obliga a guardar. Escribe la contraseña para confirmar.',
      'indirizzo_operativo': 'Dirección operativa',
      'ritiro_abituale': 'Recogida',
      'dati_fiscali': 'Datos fiscales',
      'dati_fiscali_dal_sito': 'Domicilio social, PEC y SDI se modifican desde la web; NIF, código fiscal y EORI los cambia nuestra oficina.',
      'eori_attivo': 'Activo',
      'eori_non_attivo': 'No activo',
      'sede_legale': 'Domicilio social',
      'partita_iva': 'NIF/CIF',
      'codice_fiscale': 'Código fiscal',
      'condizioni': 'Condiciones',
      'termini_pagamento': 'Condiciones de pago',
      'assicurazione': 'Seguro',
      'contrassegno': 'Contra reembolso',
      'minimo': 'mínimo',
      'supplemento_residenziale': 'Residencial',
      'supplemento_carburante': 'Combustible',
      'rubrica': 'Agenda',
      'apri_rubrica': 'Abrir la agenda',
      'nuovo_contatto': 'Nuevo contacto',
      'contatto': 'Contacto',
      'conferma_elimina_contatto': '¿Quieres eliminar este contacto de la agenda?',
      'conferma_elimina_bozza': '¿Quieres eliminar este borrador?',
      'referente': 'Persona de contacto',
      'indirizzo_2': 'Más datos de la dirección',
      'prov': 'Prov.',
      'mattino': 'Mañana',
      'pomeriggio': 'Tarde',
      'dalle': 'desde',
      'lingua': 'Idioma',
      'lingua_it': 'Italiano',
      'lingua_en': 'English',
      'lingua_es': 'Español',
      'lingua_fr': 'Français',
      'lingua_de': 'Deutsch',
      'home': 'Inicio',
      'spedizioni': 'Envíos',
      'aspetto': 'Aspecto',
      'tema_automatico': 'Automático',
      'tema_chiaro': 'Claro',
      'tema_scuro': 'Oscuro',
      'ciao_accesso': 'Hola',
      'non_apribile': 'No se puede abrir, inténtalo de nuevo',
      // Nota 373 V37: password dimenticata
      'password_dimenticata': '¿Has olvidado la contraseña?',
      // Nota 373 V41: accedi con Google
      'accedi_google': "Acceder con Google",
      'oppure': "o",
      'collega_titolo': "Vincula tu cuenta",
      'collega_spiegazione': "Esta cuenta de Google aún no está vinculada a Doc's & Parcels. Escribe una sola vez el email (o nombre de usuario) y la contraseña de tu cuenta: la próxima vez entrarás con Google.",
      'collega_conferma': "Vincular y entrar",
      'google_non_disponibile': "El acceso con Google no está disponible en este teléfono",
      'errore_google_non_valido': "No se pudo acceder con Google, inténtalo de nuevo",
      'errore_da_collegare': "Vincula tu cuenta",
      // Nota 373 V43: accedi con Apple
      'accedi_apple': "Acceder con Apple",
      'apple_non_disponibile': "El acceso con Apple no está disponible en este teléfono",
      'errore_apple_non_valido': "No se pudo acceder con Apple, inténtalo de nuevo",
      'collega_spiegazione_apple': "Este ID de Apple aún no está vinculado a Doc's & Parcels (también ocurre si elegiste ocultar tu email). Escribe una sola vez el email (o nombre de usuario) y la contraseña de tu cuenta: la próxima vez entrarás con Apple.",
      'elimina_account_testo_apple': 'La cuenta se elimina enseguida: borramos nombre, email, teléfono y tarjetas guardadas y agenda, quitamos el vínculo con tu ID de Apple y ya no podrás entrar. Se conservan los envíos, las facturas y los datos de la empresa que la ley nos obliga a guardar. Para confirmar te pediremos de nuevo el acceso con Apple.',
      'elimina_account_testo_google': 'La cuenta se elimina enseguida: borramos nombre, email, teléfono y tarjetas guardadas y agenda, y ya no podrás entrar. Se conservan los envíos, las facturas y los datos de la empresa que la ley nos obliga a guardar. Para confirmar te pediremos de nuevo el acceso con Google.',
      'recupero_titolo': 'Contraseña olvidada',
      'recupero_spiegazione': 'Escribe el email de tu cuenta: te enviamos un enlace para elegir una nueva contraseña.',
      'recupero_email': 'email',
      'recupero_invia': 'Envíame el enlace',
      'recupero_inviato': 'Si el email está registrado te hemos escrito: el enlace vale 1 hora. Revisa también la carpeta de correo no deseado.',
      'recupero_torna': 'Volver al acceso',
      'recupero_email_non_valida': 'Escribe un email válido',
      'errore_credenziali_errate': 'email o contraseña incorrectos',
      'errore_dati_mancanti': 'Escribe tu email o nombre de usuario y la contraseña',
      'errore_account_non_attivo': 'La cuenta no está activa',
      'errore_solo_clienti': 'Por ahora la app es solo para clientes',
      'errore_app_senza_area_staff': "Esta versión de la app es solo para clientes. Para entrar como operador o admin hace falta la app con el área del personal.",
      'errore_app_disattivata': "La app no está activa para tu cuenta. La web funciona como siempre: para reactivarla contacta con Doc's & Parcels.",
      'errore_genera_non_permesso': 'Desde la app no puedes generar envíos',
      'errore_troppe_richieste': 'Demasiados intentos, inténtalo de nuevo en unos minutos',
      'errore_chiave_non_valida': 'Acceso caducado: entra de nuevo',
      'errore_servizio_non_disponibile': 'Servicio no disponible, inténtalo de nuevo',
      'errore_rete': 'Sin conexión: comprueba internet e inténtalo de nuevo',
      'profilo': 'Perfil', // nota 434 V20
      'fatture_da_pagare_titolo': 'Facturas por pagar', // nota 434 V20
      'ingresso_titolo': 'Envíos en Italia y en todo el mundo', // nota 434 V20
      'ingresso_sotto': 'Presupuesto en pocos segundos y seguimiento de tus envíos.', // nota 434 V20
      'awb_o_mos': 'AWB o MOS', // nota 434 V20
      'preventivo_sotto': 'El precio en pocos segundos', // nota 434 V20
      'registrati_sotto': 'Precios reservados, agenda, facturas e historial', // nota 434 V20
      'accedi_o_crea': 'Inicia sesión o crea tu cuenta', // nota 434 V20
      'accedi_email': 'Inicia sesión con email y contraseña', // nota 434 V20
      'menu_preventivo': 'Presupuesto', // nota 434 V20
      'servizi_disponibili': 'Servicios disponibles', // nota 434 V20
      'consegna_giorni': 'Entrega en {n} días laborables', // nota 434 V20
      'consegna_giorno': 'Entrega en 1 día laborable', // nota 434 V20
      'valore_assicurato': 'Valor asegurado', // nota 434 V20
      'iva': 'IVA', // nota 434 V20
      'tocca_tariffa': 'Toca un servicio para elegirlo', // nota 434 V20
      'nuovo_preventivo': 'Nuevo presupuesto', // nota 434 V20
      'dati_password': 'Datos y contraseña', // nota 434 V21
      'aspetto_lingua': 'Apariencia e idioma', // nota 434 V21
      'tema': 'Tema', // nota 434 V21
      'scegli_notifiche': 'Notificaciones en el teléfono', // nota 434 V21
      'notifiche_telefono': 'Recibir notificaciones', // nota 434 V21
      'notifiche_telefono_testo': 'Envíos, recogidas, crédito y facturas en este teléfono', // nota 434 V21
      'notif_tabella_sotto': 'Elige qué recibir por email y qué en la campana del sitio y en la app', // nota 567 V3
      'notif_per_email': 'email',
      'notif_nel_programma': 'Programa/App',
      'notif_riga_generazione': 'Generación',
      'notif_riga_generazione_testo': 'cuando se genera el envío',
      'notif_riga_partita': 'Enviado',
      'notif_riga_partita_testo': 'cuando el envío sale',
      'notif_riga_consegnata': 'Entregado',
      'notif_riga_consegnata_testo': 'cuando el envío se entrega',
      'notif_riga_alert': 'Alerta',
      'notif_riga_alert_testo': 'problemas y envíos que seguir',
      'notif_riga_assistenza': 'Asistencia',
      'notif_riga_assistenza_testo': 'cuando hace falta tu intervención',
      'privacy': 'Privacidad', // nota 434 V21
      'condizioni_trasporto': 'Condiciones generales de transporte', // nota 434 V21
      'scegli_documenti_merce': 'Elige «Documentos» o «Mercancía»', // nota 434 V21
      'envelope_unico': 'No puedes enviar dos Envelope o un Envelope con otro embalaje. Para más bultos elige Sobre.', // nota 434 V21
      'punti_ordinati': 'Ordenados por distancia desde la ubicación elegida', // nota 434 V21
      'info_home_point': "El mensajero recoge el paquete en tu dirección y lo entrega en un centro autorizado.", // nota 464 V2
      'info_point_home': "Llevas el paquete a un centro autorizado y el mensajero lo entrega en la dirección del destinatario.", // nota 464 V2
      'info_point_point': "Llevas el paquete a un centro autorizado y el destinatario lo recoge en un centro autorizado.", // nota 464 V2
      'vedi_punti_vicini': '¿Dónde puedo dejar el paquete?', // nota 434 V21
      'punti_vicini': 'Puntos del mensajero cerca de ti', // nota 434 V21
      'punti_vicini_nota': 'Solo una ayuda: puedes dejarlo en cualquier punto del mensajero.', // nota 434 V21
      'aggiorna_contatto': 'Actualizar contacto', // nota 434 V21
      'contatto_aggiornato': 'Contacto actualizado en la agenda', // nota 434 V21
      'email_telefono_obbligatori': 'El email y el teléfono son obligatorios', // nota 434 V21
      'email_obbligatoria': "El email es obligatorio", // nota 434 V50 V56
      'prezzo_azienda_privato': 'El precio puede cambiar entre empresa y particular', // nota 434 V22
      'corriere_non_deciso': 'El mensajero de este servicio se elige al generar el envío: verás los puntos de entrega después.', // nota 434 V22
      'attenzione': "Atención", // nota 434 V26
      'ritiro_ups_a_pagamento': "Atención: con UPS la recogida es de pago. ¿Seguro que quieres continuar?", // nota 434 V26
      'es_ritiro_ko': "Recogida no reservada con el transportista", // nota 434 V26
      'spedisci_ora': "Enviar ahora", // nota 434 V28
      'spedisci_ora_sotto': "También sin cuenta, pagas con tarjeta", // nota 434 V28
      'ospite_titolo': "Enviar", // nota 434 V28
      'facoltativo': "opcional", // nota 434 V28
      'contenuto_cosa': "Qué hay dentro", // nota 434 V28
      'ritiro_domicilio': "¿Quieres la recogida a domicilio?", // nota 434 V28
      'colli': "Bultos", // nota 434 V28
      'intestata_a': "Facturada a", // nota 460
      'spedizioni_della_fattura': "Envíos de la factura", // nota 460
      'una_spedizione': "1 envío", // nota 460
      'n_spedizioni': "{n} envíos", // nota 460
      'i_tuoi_dati': "Tus datos", // nota 434 V28
      'i_tuoi_dati_testo': "Para el recibo o la factura. email y teléfono son los del remitente.", // nota 434 V28
      'codice_sdi': "Código SDI", // nota 434 V28
      'accetto_privacy': "He leído y acepto la política de privacidad", // nota 434 V28
      'accetto_condizioni': "He leído y acepto las condiciones generales de transporte", // nota 434 V28
      'dichiaro_contenuto': "Declaro que el contenido es el indicado y que no envío mercancías prohibidas", // nota 434 V28
      'leggi': "Leer", // nota 434 V28
      'paga_con_carta': "Pagar con tarjeta", // nota 434 V28
      'ospite_solo_carta': "Sin cuenta solo se paga con tarjeta. El envío sale después del pago.", // nota 434 V28
      'ospite_pagata': "Pago realizado. El envío {n} está en preparación: te enviaremos la etiqueta por email en cuanto esté lista.", // nota 434 V28
      'ospite_non_pagata': "Pago no completado: el envío no sale. Puedes volver a intentarlo.", // nota 434 V28
      'proponi_account': "¿Quieres guardar tus datos para la próxima vez? Crea la cuenta: no es obligatorio.", // nota 434 V28
      'crea_account': "Crear la cuenta", // nota 434 V28
      'no_grazie': "No, gracias", // nota 434 V28
      'scegli_come_creare_account': "Elige abajo cómo crear la cuenta: Google, Apple o email", // nota 434 V28
      'ospite_fuori_ue': "Sin cuenta, fuera de la Unión Europea solo se envían documentos: la mercancía necesita datos de aduana, regístrate o entra.", // nota 434 V28
      'completa_dati_titolo': "Completa tus datos", // nota 434 V28
      'completa_dati_testo': "Es tu primer acceso: los datos de abajo son opcionales. Tras el envío la cuenta queda pendiente de aprobación; mientras tanto puedes enviar sin cuenta.", // nota 434 V50 V56
      'errore_in_attesa_approvazione': "Tu cuenta está pendiente de aprobación. Mientras tanto puedes enviar sin cuenta", // nota 434 V28
      'gia_cliente_domanda': "¿Ya eres cliente?", // nota 478 V3
      'gia_cliente_testo': "No encontramos ningún cliente con el email de esta cuenta. Si ya eres cliente, vincula tu cuenta con email y contraseña; si eres nuevo, preparamos tu solicitud de acceso.", // nota 478 V3
      'gia_cliente_testo_apple': "Has elegido ocultar tu email a Apple, así que no podemos reconocerte. Si ya eres cliente, vincula tu cuenta con email y contraseña; si eres nuevo, preparamos tu solicitud de acceso.", // nota 478 V3
      'gia_cliente_si': "Sí, vincular", // nota 478 V3
      'gia_cliente_no': "No, soy nuevo", // nota 478 V3
      'proposta_collega': "¿Quieres entrar con un toque la próxima vez? Vincula tu cuenta de Google o Apple.", // nota 478 V3
      'proposta_collega_google': "¿Quieres entrar con un toque la próxima vez? Vincula tu cuenta de Google.", // nota 478 V3
      'collega_google': "Vincular Google", // nota 478 V3
      'collega_apple': "Vincular Apple", // nota 478 V3
      'collegamento_fatto': "Hecho: la próxima vez puedes entrar con un toque", // nota 478 V3
      'errore_gia_collegato': "Esta cuenta ya está vinculada a otro cliente", // nota 478 V3
      'errore_gia_in_attesa': "Tu solicitud ya está pendiente de aprobación", // nota 478 V3
      'inquadra_codice': "Escanea el código", // nota 434 V28
      'inquadra_codice_testo': "Encuadra el QR de Doc's & Parcels o el código de barras de la etiqueta del transportista", // nota 434 V28
      'fotocamera_negata': "Para leer el código permite el uso de la cámara en los ajustes del teléfono", // nota 434 V28
      'prenota_nuovo_ritiro': "Reservar una nueva recogida", // nota 434 V29
      'i_tuoi_ritiri': "Tus recogidas", // nota 434 V29
      'copertura_solo_fuori_ue': "Solo para envíos fuera de la Unión Europea", // nota 434 V29
      // nota 434 V50 V35: preventivo e nuova spedizione
      'peso_kg_breve': 'Peso kg',
      'lung_cm': 'Largo cm',
      'larg_cm': 'Ancho cm',
      'alt_cm': 'Alto cm',
      // nota 643: misura della scatola con la fotocamera
      'misura': "Medir",
      'misura_titolo': "Medir la caja",
      'misura_fotocamera': "Para medir permite el uso de la cámara en los ajustes del teléfono, o escribe las medidas", // nota 658
      'misura_passo1': "Apunta a una esquina de abajo, donde la caja toca la superficie, y toca +",
      'misura_passo2': "Sigue el borde de abajo hasta la esquina siguiente y toca +",
      'misura_passo3': "Gira la esquina: sigue el otro borde de abajo hasta el final y toca +",
      'misura_passo4': "Ahora sube por la arista hasta arriba y toca +",
      'misura_vicino': "Estás demasiado cerca: aleja un poco el teléfono",
      'misura_lontano': "Estás demasiado lejos: acércate a la caja",
      'misura_dall_alto': "Mira la caja un poco más desde arriba",
      'misura_di_lato': "Para el alto mira la caja de lado, no desde arriba",
      'misura_spigolo': "Apunta a la arista que sube desde la última esquina",
      'misura_squadra': "Sigue el borde que sale en ángulo recto de la última esquina",
      'misura_spostati': "Mueve el puntero hasta la esquina siguiente",
      'misura_non_riesco': "Aquí no consigo medir: prueba con más luz o escribe las medidas a mano",
      'misura_non_supportata': "Este teléfono no puede medir con la cámara: escribe las medidas a mano",
      'misura_segna': "Marcar la esquina",
      'misura_indietro': "Quitar la última esquina",
      'misura_scrivi': "Escribe las medidas",
      'misura_torna': "Cámara",
      'misura_muovi': "Mueve despacio el teléfono alrededor de la caja",
      'misura_trovate': "Medidas encontradas",
      'misura_lunghezza': "Largo",
      'misura_larghezza': "Ancho",
      'misura_altezza': "Alto",
      'misura_usa': "Usar estas medidas",
      'misura_rifai': "Repetir",
      'misura_correggi': "Revisa las medidas: de 1 a 400 cm",
      'misura_installa': "Instala el servicio de realidad aumentada y vuelve aquí",
      'misura_non_riuscita': "No se ha podido medir con este teléfono. Escribe las medidas a mano",
      'tariffa': 'Tarifa',
      'spedizione_senza_ritiro': 'Envío generado sin recogida',
      'spedizione_numero': 'Envío {n}',
      'peso_e_misure': "Peso y medidas", // nota 434 V29
      'dogana_titolo': "Aduana", // nota 434 V29
      'dogana_spiegazione': "Fuera de la Unión Europea la mercancía se declara: con estos datos preparamos la factura proforma para la aduana.", // nota 434 V29
      'dogana_motivo': "Motivo de la exportación", // nota 434 V29
      'dogana_articolo': "Artículo", // nota 434 V29
      'dogana_togli_articolo': "Quitar artículo", // nota 434 V29
      'dogana_descrizione': "Descripción del artículo", // nota 434 V29
      'dogana_quantita': "Cantidad", // nota 434 V29
      'dogana_valore_unitario': "Valor unitario €", // nota 434 V29
      'dogana_hs': "Código HS", // nota 434 V29
      'dogana_origine': "País de origen", // nota 434 V29
      'dogana_aggiungi_articolo': "Añadir artículo", // nota 434 V29
      'dogana_totale': "Valor total", // nota 434 V29
      'registrazione_testo': "Para registrarte basta el email: los demás datos son opcionales. Revisamos la solicitud y te escribimos en cuanto la cuenta esté activa. Mientras tanto puedes enviar con «Enviar ahora».", // nota 434 V50 V56
      'prima_documenti_o_merce': "Primero elige Documentos o Mercancía", // nota 434 V31
      'errore_generico': 'Algo ha fallado, inténtalo de nuevo',
    },
    'fr': {
      'contatti': 'Contacts', // 24.11.26
      'notifiche': 'Notifications', // nota 392 V2
      'segna_tutte_lette': 'Tout marquer comme lu',
      'tastiera_fine': 'Terminé',
      'nessuna_notifica': 'Aucune notification',
      'x_di_y': '{x} sur {y}', // nota 550
      'spedisci_a_contatto': 'Expédier à cette adresse',
      'ricevi_da_contatto': 'Recevoir de cette adresse', // nota 434 V50 V35
      'account_sezione': 'Compte', // nota 434 V50 V35
      'codice_iva': 'Code TVA', // nota 434 V50 V35
      'stato_bozza': 'Brouillon', // nota 390
      'domanda_biometria': "Voulez-vous utiliser Face ID ou votre empreinte pour vous connecter la prochaine fois ?",
      'motivo_sblocco': "Déverrouillez pour ouvrir Doc's & Parcels",
      'sblocco_titolo': 'Vérification requise',
      'sblocco_suggerimento': 'Confirmez votre identité',
      'annulla': 'Annuler',
      // Nota 538 V2: assistenza remota nell'app
      'assistenza_remota': 'Assistance à distance',
      'assistenza_richiedi': "Demander l'assistance à distance",
      'assistenza_detta': "Dictez ce code à l'opérateur au téléphone : il pourra voir votre app pour vous aider.",
      'assistenza_chiede': '{operatore} demande à voir votre app pour vous aider. Si vous êtes au téléphone avec lui, dictez-lui ce code.',
      'assistenza_solo_app': 'Il verra uniquement cette app, jamais les autres. Mots de passe et données de carte restent masqués.',
      'assistenza_rifiuta': 'Refuser',
      'assistenza_in_corso': 'Assistance avec {operatore}',
      'assistenza_non_riuscita': "Impossible de demander l'assistance, réessayez",
      'sblocca': 'Déverrouiller',
      'usa_password': 'Se connecter avec email et mot de passe',
      'email': "email ou nom d'utilisateur",
      'password': 'Mot de passe',
      'entra': 'Se connecter',
      'esci': 'Se déconnecter',
      'conferma_uscita': "Voulez-vous vous déconnecter de l'app sur ce téléphone ?",
      'si': 'Oui',
      'no': 'Non',
      'ciao': 'Bonjour',
      'codice_cliente': 'Code client',
      'saldo': 'Crédit disponible',
      'saldo_non_attivo': 'Crédit prépayé non actif',
      'aggiorna': 'Actualiser',
      'nuova_spedizione': 'Nouvel envoi',
      // 23.11.26: scritte brevi delle voci della home
      'home_spedizione': 'Envoi',
      'home_spedisci': 'Expédier', // nota 641 V2
      'home_calcola': 'Calculer',
      'lettera_vettura': 'Lettre de transport',
      'peso_totale': 'Poids total',
      'peso_reale': 'Poids', // nota 434 V50 V41 V2
      'dimensioni': 'Dimensions',
      'peso_dimensioni': 'Poids et dimensions',
      'mittente': 'Expéditeur',
      'destinatario': 'Destinataire',
      'colli_titolo': 'Colis',
      'servizio': 'Service',
      'ritiro': 'Enlèvement',
      'riepilogo': 'Récapitulatif',
      'avanti': 'Suivant',
      'indietro': 'Retour',
      'invia_richiesta': 'Envoyer la demande',
      'scegli_da_rubrica': "Choisir dans le carnet d'adresses",
      'cerca_rubrica': 'Rechercher dans le carnet',
      'rubrica_vuota': 'Aucun contact trouvé',
      'salva_in_rubrica': 'Enregistrer dans le carnet',
      'rubrica_non_salvata': 'Contact non enregistré dans le carnet',
      'societa': 'Société',
      'nome': 'Nom',
      'indirizzo': 'Adresse',
      'provincia': 'Dép.',
      'telefono': 'Téléphone',
      'email_campo': 'email',
      'cap_citta_errore': "Le code postal {cap} ne correspond pas à {citta} : corrigez-le",
      'provincia_non_riconosciuta': "Province « {p} » non reconnue : saisissez le sigle à 2 lettres (ex. RM)",
      'cellulare_dest_non_valido': "Le portable du destinataire {numero} n'est pas valide : corrigez-le pour continuer.",
      'cellulare_bordo_dest': 'Portable du destinataire non valide',
      'cellulare_mitt_non_valido': "Le portable de l'expéditeur {numero} n'est pas valide : corrigez-le pour continuer.",
      'cellulare_bordo_mitt': "Portable de l'expéditeur non valide",
      'cellulare_nove_cifre': 'Êtes-vous sûr que le portable a 9 chiffres ? Le numéro indiqué est {numero}.',
      'si_e_questo': "Oui, c'est bien ça",
      'no_correggo': 'Non, je corrige',
      'manca_civico': "Il manque le numéro : ajoutez-le après la rue (ou écrivez snc s'il n'existe pas)",
      'imballaggio': 'Emballage',
      'descrizione_contenuto': 'Description du contenu',
      'destinatario_e': 'Le destinataire est',
      'azienda': 'Une entreprise',
      'privato': 'Un particulier',
      'fuori_ue_dal_sito': "Les envois de marchandises hors de l'Union européenne nécessitent les données douanières : complétez-le depuis l'ordinateur",
      'scegli_servizio': "Choisissez un service",
      'punto_partenza': 'Centre agréé de départ', // nota 464 V7
      'punto_arrivo': 'Centre agréé de livraison', // nota 464 V7
      'scegli_punto': "Choisissez le point pour ce service",
      'etichetta_home_point': "Livraison dans un centre agréé", // nota 461 V3
      'etichetta_domicilio': 'Livraison à domicile', // nota 464 V7
      'etichetta_point_home': "Départ depuis un centre agréé", // nota 461 V3
      'etichetta_point_point': "Départ et livraison dans un centre agréé", // nota 461 V3
      'togli_punto': "Retirer le point", // nota 461 V3
      'cambia_punto': "Modifier", // nota 462 V2
      'profilo_sola_lettura': "Profil de démonstration : vous pouvez le consulter, mais pas le modifier.", // nota 532
      'punto_tolto_servizio': "Le point choisi a été retiré : ce service livre à l'adresse du destinataire.", // nota 510 V27
      'punto_non_valido': "Le point choisi n'est plus disponible avec ce service ou avec les nouvelles données : choisissez-en un autre.", // nota 461 V3
      'servizio_preventivo_non_disponibile': "Le service choisi dans le devis n'est pas disponible avec ces données : choisissez un autre service.", // nota 530
      'prezzo_ricalcolato': "Le prix a été recalculé avec vos choix : vérifiez le total et appuyez à nouveau sur Envoyer.", // nota 530
      'nessun_punto': 'Aucun point disponible pour ce service',
      'data_spedizione': "Date d'envoi",
      'vuoi_ritiro': "Voulez-vous que nous passions l'enlever ?",
      'senza_ritiro_testo': "Vous apporterez le colis au transporteur ou au point choisi",
      'avviso_ore_11': "Les demandes après 11 h passent au jour ouvrable suivant", // nota 436 V2
      'porta_al_punto': "Vous apporterez le colis au centre agréé de départ :", // nota 464 V7
      'scegli_ritiro': "Choisissez si vous voulez l'enlèvement",
      'giorno_ritiro': "Jour d'enlèvement",
      'limite_ritiro': "L'enlèvement peut être réservé au maximum 4 jours ouvrables à l'avance",
      'mattino_dalle': 'Matin de',
      'pomeriggio_dalle': 'Après-midi de',
      'alle': 'À',
      'pronti_dalle': 'Prêt à partir de',
      'punto_ritiro': "Point d'enlèvement",
      'note_ritiro': "Notes d'enlèvement",
      // nota 434 V50 V35: fatture e ritiri
      'ritiri_presso': 'Enlèvement chez',
      'ritiri_peso_totale': 'Poids total',
      'ritiri_peso_dimensioni': 'Poids et dimensions',
      'fatture_imponibile': 'Montant HT',
      'fatture_non_imponibile': 'Non imposable', // nota 434 V50 V46
      'fatture_scarica_pdf': 'Télécharger le PDF',
      'fatture_pagamento': 'Paiement',
      'totale': 'Total',
      'come_paghi': 'Paiement',
      'paga_credito': 'Crédit',
      'credito_residuo': 'Crédit disponible',
      'paga_carta': 'Carte',
      'paga_bonifico': 'Virement',
      'scegli_pagamento': "Choisissez comment payer",
      'spedizione_inviata': 'Demande envoyée : envoi {n}',
      'pagamento_carta': 'Paiement par carte',
      'pagamento_riuscito': 'Paiement réussi : envoi {n} envoyé',
      'pagamento_non_riuscito': 'Paiement refusé',
      'pagamento_non_completato': 'Paiement non terminé',
      'pagamento_riprova_testo': "L'envoi attend le paiement. Vous pouvez réessayer maintenant ou revenir au brouillon et payer plus tard.",
      'riprova': 'Réessayer',
      'torna_alla_bozza': 'Retour au brouillon',
      'pagamento_annullato_bozza': "L'envoi est revenu dans les brouillons : vous le trouvez aussi dans l'espace client du site",
      'bonifico_testo': "Pour terminer le paiement, faites un virement avec ces données :",
      'banca': 'Banque',
      'intestato_a': 'Titulaire',
      'importo': 'Montant',
      'causale': 'Motif',
      'copia': 'Copier',
      'ok': 'Ok',
      'preventivo_veloce': 'Devis',
      'partenza': 'Départ',
      'arrivo': 'Arrivée',
      'nazione': 'Pays',
      'cap': 'Code postal',
      'citta': 'Ville',
      'cerca_nazione': 'Rechercher le pays',
      'nessuna_nazione': 'Aucun pays trouvé',
      'documenti': 'Documents',
      'in_lavorazione': 'En préparation',
      'in_richiesta': 'Demandé', // nota 652: come il sito
      'merce': 'Marchandise',
      'collo': 'Colis',
      'peso_kg': 'Poids (kg)',
      'lunghezza_cm': 'Long.',
      'larghezza_cm': 'Larg.',
      'altezza_cm': 'Haut.',
      'aggiungi_collo': 'Ajouter un colis',
      'togli_collo': 'Retirer le colis',
      'calcola': 'Calculer',
      'tariffe': 'Tarifs',
      'iva_inclusa': 'TVA incl.',
      'area_remota': 'Zone éloignée', // nota 457 V3
      'picco_stagionale': 'Haute saison', // nota 561
      'errore_campi_mancanti': "Remplissez les champs en rouge",
      'errore_nessuna_tariffa': 'Aucun tarif pour ce trajet',
      'errore_documenti_oltre_peso': 'Les documents pèsent au maximum 2,5 kg : choisissez Marchandise',
      'le_mie_spedizioni': 'Mes envois',
      'filtro_tutte': 'Tous',
      'filtro_transito': 'En transit',
      'filtro_consegnate': 'Livrés',
      'filtro_bozze': 'Brouillons',
      'cerca_spedizione': 'Rechercher par MOS, AWB, destinataire ou ville',
      'filtro_data': 'Filtrer par date',
      'torna_su': 'Revenir en haut',
      'togli_date': 'Effacer les dates',
      'nessuna_spedizione': 'Aucun envoi',
      'da_completare_sul_sito': "Cet envoi doit être complété sur le site, dans l'espace client.",
      'chiudi': 'Fermer',
      'spedizione_non_trovata': 'Envoi introuvable',
      'tracciamento': 'Suivi',
      'nessun_passaggio': 'Aucun événement pour le moment',
      'documenti_spedizione': 'Documents',
      'nessun_documento': 'Aucun document disponible',
      'doc_etichetta': 'Étiquette',
      'doc_proforma': 'Facture proforma',
      'doc_reso': 'Code QR pour le retour',
      'doc_allegato': 'Pièce jointe',
      'documento_non_disponibile': 'Document non disponible',
      'documento_non_apribile': "Le document ne peut pas s'ouvrir sur ce téléphone",
      'solo_mittente': "Cet envoi est payé par un autre client : vous le voyez en tant qu'expéditeur, en lecture seule.",
      'invia_etichetta_mittente': "Envoyer l'étiquette à l'expéditeur",
      'invia_per_email': 'Par email',
      'email_mittente': "email de l'expéditeur",
      'invia': 'Envoyer',
      'email_non_valida': 'Saisissez une adresse email valide',
      'etichetta_inviata': 'Étiquette envoyée',
      'pagamenti_fatture': 'Factures et paiements',
      'da_pagare': 'À payer',
      'fatture': 'Factures',
      'credito': 'Crédit',
      'metodo_credito': 'Avec le crédit prépayé',
      'metodo_carta': 'Par carte',
      'metodo_bonifico': 'Par virement',
      'pagamento_ok': 'Paiement réussi',
      'paga_con_bonifico': 'Payer par virement',
      'pagato_col_credito': 'Payé avec le crédit prépayé',
      'paga_entro': 'À payer avant le',
      'paga': 'Payer',
      // nota 434 V7
      'calcola_preventivo': 'Calculer un devis',
      'traccia_spedizione': 'Suivre un envoi',
      'traccia_numero': 'Numéro AWB ou MOS',
      'traccia': 'Suivre',
      'traccia_non_trovata': 'Aucun envoi avec ce numéro',
      'traccia_troppe_ricerche': 'Trop de recherches : réessayez dans quelques minutes',
      'traccia_numero_non_valido': 'Saisissez un numéro AWB ou MOS valide',
      'traccia_corriere_non_risponde': 'Le transporteur ne répond pas : les étapes ne sont peut-être pas à jour',
      'consegnata_il': 'Livré le',
      'consegna_prevista': 'Livraison prévue',
      'registrati_per_spedire': 'Inscrivez-vous pour expédier',
      'accedi': 'Se connecter',
      'prezzi_pubblici': 'Tarifs publics : en vous connectant avec votre compte, vous voyez vos tarifs.',
      'parola_elimina': 'supprimer',
      'elimina_scrivi_parola': 'Dernière confirmation : saisissez « {parola} » pour supprimer votre compte.',
      // nota 434 V6
      'non_hai_account': "Vous n'avez pas de compte ?",
      'registrati': "S'inscrire",
      'misure': 'Dimensions',
      'contenuto': 'Contenu',
      'orari_ritiro': "Horaires d'enlèvement",
      'orario_dalle_alle': "L'heure « de » doit être avant l'heure « à »",
      'fuori_ue_avviso': "Destination hors de l'Union européenne : pour la marchandise nous demandons les données douanières avec les colis", // nota 434 V29
      'copertura_documenti': 'Assurer les documents', // nota 434 V29
      'assicurazione_costo': "Elle coûte {percentuale} de la valeur, minimum {minimo}. Laissez vide si vous ne souhaitez pas d'assurance.",
      'elim_conferma_riserva': "Voulez-vous demander la suppression de cet envoi ? L'agence la confirmera.",
      'elim_richiesta_inviata_riserva': "Demande envoyée : l'agence supprimera l'envoi et vous préviendra.",
      'stato_richiesta_elim': 'Suppression demandée', // nota 652
      'copiato': 'Copié',
      'apri_mappa': 'Ouvrir la carte',
      'fattura': 'Facture',
      'scadenza': 'Échéance',
      'filtro_fatture_tutte': 'Toutes',
      'filtro_fatture_da_pagare': 'À payer',
      'filtro_fatture_pagate': 'Payées',
      'nessuna_fattura': 'Aucune facture',
      'nota_credito': 'Avoir',
      'fattura_pagata': 'Payée',
      'fattura_scaduta': 'Échue',
      'fattura_da_pagare': 'À payer',
      'data': 'Date',
      'pagata_il': 'Payée le',
      'acconti': 'Acomptes',
      'righe_fattura': 'Détail',
      'apri_pdf': 'Ouvrir le PDF',
      'ricarica_credito': 'Recharger le crédit',
      'ricarica_minima': 'La recharge minimale est de € 10,00',
      'ricarica_in_attesa': 'La recharge apparaîtra dans votre crédit dès que notre bureau l\'aura enregistrée.',
      'soglia_credito': 'Me prévenir sous',
      'mov_ricarica': 'Recharge',
      'mov_storno': 'Annulation',
      'mov_impegno': 'Demandé',
      'mov_spedizione': 'Envoi',
      'mov_addebito': 'Débit',
      'ricariche': 'Recharges',
      'costo_spedizione': "Coût de l'envoi",
      'invia_etichetta': "Envoyer l'étiquette",
      'invia_etichetta_testo': "Choisissez comment envoyer l'étiquette à imprimer et à coller sur le colis.",
      'whatsapp': 'WhatsApp',
      'numero_whatsapp': 'Numéro WhatsApp',
      'apri_whatsapp': 'Ouvrir WhatsApp',
      // Nota 527: condividere il tracciamento
      'condividi': 'Partager',
      'condividi_tracciamento_testo': "Choisissez comment partager le suivi : le message est déjà écrit et vous choisissez à qui l'envoyer.",
      'numero_tracciamento': 'Numéro de suivi',
      'segui_spedizione': "Suivre l'envoi",
      'oggetto_tracciamento': "Suivi de l'envoi",
      'soglia_avviso': "Seuil d'alerte",
      'notifica_soglia': 'Alerte de seuil',
      'in_piu': 'en plus',
      'accesso_biometrico': 'Se connecter avec Face ID ou empreinte',
      'biometria_non_disponibile': "Face ID ou l'empreinte ne sont pas actifs sur ce téléphone : vérifiez les réglages du téléphone",
      'biometria_non_riuscita': 'Déverrouillage échoué',
      'spedisci': 'Expédier',
      'doc_etichetta_breve': 'Étiquette',
      'soglia_spiegazione': 'Quand le crédit passe sous ce montant, nous vous envoyons une alerte pour le recharger à temps.',
      'prenota_ritiro': 'Réserver un enlèvement',
      'ritiri': "Enlèvements",
      'nessun_ritiro': "Aucun enlèvement",
      'vettore': "Transporteur",
      'rit_prenotato': "Réservé",
      'rit_da_prenotare': "Demandé",
      'rit_annullato': "Annulé",
      'ritiro_duplicato': "Un enlèvement existe déjà à la même adresse pour le même jour.",
      'indirizzo_ritiro': "Adresse d'enlèvement",
      'corriere_ritiro': 'Transporteur',
      'chiedi_ritiro': "Demander l'enlèvement",
      'ritiro_richiesto': "Demande d'enlèvement envoyée",
      'tipologia': 'Type',
      'formato_cap': 'Format du code postal',
      'cap_non_trovato': 'Code postal introuvable pour cette ville, vérifiez-le', // nota 725 V3 (avviso, non blocca)
      'cap_incompleto': 'Code postal incomplet, vérifiez-le', // nota 725 V3 (blocca)
      'formato_cap_assente': 'Format non indiqué',
      'esempio': 'Exemple',
      'pulisci_campi': 'Effacer les champs',
      'inverti': 'Inverser départ et arrivée',
      'ultime_spedizioni': 'Derniers envois',
      // nota 434 V50 V33: box e card della home
      'home_da': 'De',
      'home_a': 'À',
      'misure_sicuro': 'Les dimensions sont-elles correctes ? Ce carton a un poids volumétrique de {kg} kg',
      'correggi': 'Corriger',
      'prenotazione_ritiro': 'Réservation',
      'stato': 'Statut',
      'movimenti': 'Mouvements',
      'nessun_movimento': 'Aucun mouvement',
      'il_mio_profilo': 'Mon profil',
      'il_mio_account': 'Mon compte',
      'la_mia_scheda': 'Mes coordonnées',
      'cognome': 'Nom',
      'nome_utente': "Nom d'utilisateur",
      'registrato_il': 'Inscrit le',
      'ultimo_accesso': 'Dernier accès',
      'modifica': 'Modifier',
      'salva': 'Enregistrer',
      'salvato': 'Enregistré',
      'elimina': 'Supprimer',
      'cambia_password': 'Changer le mot de passe',
      'password_attuale': 'Mot de passe actuel',
      'password_nuova': 'Nouveau mot de passe',
      'password_conferma': 'Répétez le nouveau mot de passe',
      'password_regola': "Au moins 8 caractères, différent de l'actuel.",
      'password_cambiata': 'Mot de passe changé',
      'scegli_foto': 'Choisir une photo',
      'scatta_foto': 'Prendre une photo',
      'togli_foto': 'Retirer la photo',
      'foto_non_caricata': 'Photo non envoyée, réessayez',
      'elimina_account': 'Supprimer le compte',
      'elimina_account_testo': "Le compte est supprimé immédiatement : nous effaçons le nom, l'email, le téléphone, le mot de passe et les cartes enregistrées et le carnet d'adresses, et vous ne pourrez plus vous connecter. Les envois, les factures et les données de l'entreprise que la loi nous oblige à conserver restent. Saisissez le mot de passe pour confirmer.",
      'indirizzo_operativo': 'Adresse opérationnelle',
      'ritiro_abituale': 'Enlèvement',
      'dati_fiscali': 'Données fiscales',
      'dati_fiscali_dal_sito': "Siège social, PEC et SDI se modifient sur le site ; le numéro de TVA, le code fiscal et l'EORI sont modifiés par notre bureau.",
      'eori_attivo': 'Actif',
      'eori_non_attivo': 'Inactif',
      'sede_legale': 'Siège social',
      'partita_iva': 'Numéro de TVA',
      'codice_fiscale': 'Code fiscal',
      'condizioni': 'Conditions',
      'termini_pagamento': 'Conditions de paiement',
      'assicurazione': 'Assurance',
      'contrassegno': 'Contre-remboursement',
      'minimo': 'minimum',
      'supplemento_residenziale': 'Résidentiel',
      'supplemento_carburante': 'Carburant',
      'rubrica': 'Carnet d\'adresses',
      'apri_rubrica': 'Ouvrir le carnet d\'adresses',
      'nuovo_contatto': 'Nouveau contact',
      'contatto': 'Contact',
      'conferma_elimina_contatto': 'Voulez-vous supprimer ce contact du carnet d\'adresses ?',
      'conferma_elimina_bozza': 'Voulez-vous supprimer ce brouillon ?',
      'referente': 'Personne de contact',
      'indirizzo_2': "Complément d'adresse",
      'prov': 'Prov.',
      'mattino': 'Matin',
      'pomeriggio': 'Après-midi',
      'dalle': 'de',
      'lingua': 'Langue',
      'lingua_it': 'Italiano',
      'lingua_en': 'English',
      'lingua_es': 'Español',
      'lingua_fr': 'Français',
      'lingua_de': 'Deutsch',
      'home': 'Accueil',
      'spedizioni': 'Envois',
      'aspetto': 'Apparence',
      'tema_automatico': 'Automatique',
      'tema_chiaro': 'Clair',
      'tema_scuro': 'Sombre',
      'ciao_accesso': 'Bonjour',
      'non_apribile': "Impossible d'ouvrir, réessayez",
      // Nota 373 V37: password dimenticata
      'password_dimenticata': 'Mot de passe oublié ?',
      // Nota 373 V41: accedi con Google
      'accedi_google': "Se connecter avec Google",
      'oppure': "ou",
      'collega_titolo': "Associez votre compte",
      'collega_spiegazione': "Ce compte Google n'est pas encore associé à Doc's & Parcels. Saisissez une seule fois l'email (ou le nom d'utilisateur) et le mot de passe de votre compte : la prochaine fois, vous vous connecterez avec Google.",
      'collega_conferma': "Associer et se connecter",
      'google_non_disponibile': "La connexion avec Google n'est pas disponible sur ce téléphone",
      'errore_google_non_valido': "Connexion avec Google impossible, réessayez",
      'errore_da_collegare': "Associez votre compte",
      // Nota 373 V43: accedi con Apple
      'accedi_apple': "Se connecter avec Apple",
      'apple_non_disponibile': "La connexion avec Apple n'est pas disponible sur ce téléphone",
      'errore_apple_non_valido': "Connexion avec Apple impossible, réessayez",
      'collega_spiegazione_apple': "Cet identifiant Apple n'est pas encore associé à Doc's & Parcels (cela arrive aussi si vous avez choisi de masquer votre email). Saisissez une seule fois l'email (ou le nom d'utilisateur) et le mot de passe de votre compte : la prochaine fois, vous vous connecterez avec Apple.",
      'elimina_account_testo_apple': "Le compte est supprimé immédiatement : nous effaçons le nom, l'email, le téléphone et les cartes enregistrées et le carnet d'adresses, nous supprimons le lien avec votre identifiant Apple et vous ne pourrez plus vous connecter. Les envois, les factures et les données de l'entreprise que la loi nous oblige à conserver restent. Pour confirmer, nous vous demanderons de vous reconnecter avec Apple.",
      'elimina_account_testo_google': "Le compte est supprimé immédiatement : nous effaçons le nom, l'email, le téléphone et les cartes enregistrées et le carnet d'adresses, et vous ne pourrez plus vous connecter. Les envois, les factures et les données de l'entreprise que la loi nous oblige à conserver restent. Pour confirmer, nous vous demanderons de vous reconnecter avec Google.",
      'recupero_titolo': 'Mot de passe oublié',
      'recupero_spiegazione': "Saisissez l'email de votre compte : nous vous envoyons un lien pour choisir un nouveau mot de passe.",
      'recupero_email': 'email',
      'recupero_invia': 'Envoyez-moi le lien',
      'recupero_inviato': "Si l'email est enregistré, nous vous avons écrit : le lien est valable 1 heure. Vérifiez aussi vos courriers indésirables.",
      'recupero_torna': 'Retour à la connexion',
      'recupero_email_non_valida': 'Saisissez une email valide',
      'errore_credenziali_errate': 'email ou mot de passe incorrect',
      'errore_dati_mancanti': "Saisissez votre email ou nom d'utilisateur et le mot de passe",
      'errore_account_non_attivo': "Le compte n'est pas actif",
      'errore_solo_clienti': "Pour l'instant, l'app est réservée aux clients",
      'errore_app_senza_area_staff': "Cette version de l'app est réservée aux clients. Les opérateurs et les admins ont besoin de l'app avec l'espace du personnel.",
      'errore_app_disattivata': "L'app n'est pas active pour votre compte. Le site fonctionne comme d'habitude : pour la réactiver, contactez Doc's & Parcels.",
      'errore_genera_non_permesso': "Depuis l'app, vous ne pouvez pas générer d'expéditions",
      'errore_troppe_richieste': 'Trop de tentatives, réessayez dans quelques minutes',
      'errore_chiave_non_valida': 'Accès expiré : reconnectez-vous',
      'errore_servizio_non_disponibile': 'Service indisponible, réessayez',
      'errore_rete': 'Pas de connexion : vérifiez internet et réessayez',
      'profilo': 'Profil', // nota 434 V20
      'fatture_da_pagare_titolo': 'Factures à payer', // nota 434 V20
      'ingresso_titolo': 'Expéditions en Italie et dans le monde', // nota 434 V20
      'ingresso_sotto': 'Un devis en quelques secondes et le suivi de vos envois.', // nota 434 V20
      'awb_o_mos': 'AWB ou MOS', // nota 434 V20
      'preventivo_sotto': 'Le prix en quelques secondes', // nota 434 V20
      'registrati_sotto': "Prix réservés, carnet d'adresses, factures et historique", // nota 434 V20
      'accedi_o_crea': 'Connectez-vous ou créez votre compte', // nota 434 V20
      'accedi_email': 'Connexion avec e-mail et mot de passe', // nota 434 V20
      'menu_preventivo': 'Devis', // nota 434 V20
      'servizi_disponibili': 'Services disponibles', // nota 434 V20
      'consegna_giorni': 'Livraison en {n} jours ouvrés', // nota 434 V20
      'consegna_giorno': 'Livraison en 1 jour ouvré', // nota 434 V20
      'valore_assicurato': 'Valeur assurée', // nota 434 V20
      'iva': 'TVA', // nota 434 V20
      'tocca_tariffa': 'Touchez un service pour le choisir', // nota 434 V20
      'nuovo_preventivo': 'Nouveau devis', // nota 434 V20
      'dati_password': 'Données et mot de passe', // nota 434 V21
      'aspetto_lingua': 'Apparence et langue', // nota 434 V21
      'tema': 'Thème', // nota 434 V21
      'scegli_notifiche': 'Notifications sur le téléphone', // nota 434 V21
      'notifiche_telefono': 'Recevoir les notifications', // nota 434 V21
      'notifiche_telefono_testo': 'Envois, enlèvements, crédit et factures sur ce téléphone', // nota 434 V21
      'notif_tabella_sotto': 'Choisissez ce que vous recevez par email et ce que vous recevez dans la cloche du site et dans l\'app', // nota 567 V3
      'notif_per_email': 'email',
      'notif_nel_programma': 'Programme/App',
      'notif_riga_generazione': 'Génération',
      'notif_riga_generazione_testo': 'quand l\'envoi est généré',
      'notif_riga_partita': 'Parti',
      'notif_riga_partita_testo': 'quand l\'envoi part',
      'notif_riga_consegnata': 'Livré',
      'notif_riga_consegnata_testo': 'quand l\'envoi est livré',
      'notif_riga_alert': 'Alerte',
      'notif_riga_alert_testo': 'problèmes et envois à suivre',
      'notif_riga_assistenza': 'Assistance',
      'notif_riga_assistenza_testo': 'quand votre intervention est nécessaire',
      'privacy': 'Confidentialité', // nota 434 V21
      'condizioni_trasporto': 'Conditions générales de transport', // nota 434 V21
      'scegli_documenti_merce': 'Choisissez «Documents» ou «Marchandise»', // nota 434 V21
      'envelope_unico': 'Vous ne pouvez pas envoyer deux Envelope ou un Envelope avec un autre emballage. Pour plusieurs colis choisissez Pochette.', // nota 434 V21
      'punti_ordinati': "Triés par distance depuis l'adresse choisie", // nota 434 V21
      'info_home_point': "Le transporteur enlève le colis à votre adresse et le livre dans un centre agréé.", // nota 464 V2
      'info_point_home': "Vous déposez le colis dans un centre agréé et le transporteur le livre à l'adresse du destinataire.", // nota 464 V2
      'info_point_point': "Vous déposez le colis dans un centre agréé et le destinataire le retire dans un centre agréé.", // nota 464 V2
      'vedi_punti_vicini': 'Où puis-je déposer le colis ?', // nota 434 V21
      'punti_vicini': 'Points du transporteur près de vous', // nota 434 V21
      'punti_vicini_nota': "Simple aide : vous pouvez le déposer dans n'importe quel point du transporteur.", // nota 434 V21
      'aggiorna_contatto': 'Mettre à jour le contact', // nota 434 V21
      'contatto_aggiornato': "Contact mis à jour dans le carnet d'adresses", // nota 434 V21
      'email_telefono_obbligatori': "L'e-mail et le téléphone sont obligatoires", // nota 434 V21
      'email_obbligatoria': "L'e-mail est obligatoire", // nota 434 V50 V56
      'prezzo_azienda_privato': 'Le prix peut varier entre entreprise et particulier', // nota 434 V22
      'corriere_non_deciso': "Le transporteur de ce service est choisi à la création de l'envoi : vous verrez les points de dépôt ensuite.", // nota 434 V22
      'attenzione': "Attention", // nota 434 V26
      'ritiro_ups_a_pagamento': "Attention : avec UPS, l'enlèvement est payant. Voulez-vous vraiment continuer ?", // nota 434 V26
      'es_ritiro_ko': "Enlèvement non réservé auprès du transporteur", // nota 434 V26
      'spedisci_ora': "Expédier maintenant", // nota 434 V28
      'spedisci_ora_sotto': "Même sans compte, payez par carte", // nota 434 V28
      'ospite_titolo': "Expédier", // nota 434 V28
      'facoltativo': "facultatif", // nota 434 V28
      'contenuto_cosa': "Ce qu'il y a dedans", // nota 434 V28
      'ritiro_domicilio': "Voulez-vous un enlèvement à domicile ?", // nota 434 V28
      'colli': "Colis", // nota 434 V28
      'intestata_a': "Facturée à", // nota 460
      'spedizioni_della_fattura': "Envois de la facture", // nota 460
      'una_spedizione': "1 envoi", // nota 460
      'n_spedizioni': "{n} envois", // nota 460
      'i_tuoi_dati': "Vos coordonnées", // nota 434 V28
      'i_tuoi_dati_testo': "Pour le reçu ou la facture. email et téléphone sont ceux de l'expéditeur.", // nota 434 V28
      'codice_sdi': "Code SDI", // nota 434 V28
      'accetto_privacy': "J'ai lu et j'accepte la politique de confidentialité", // nota 434 V28
      'accetto_condizioni': "J'ai lu et j'accepte les conditions générales de transport", // nota 434 V28
      'dichiaro_contenuto': "Je déclare que le contenu est celui indiqué et que je n'expédie pas de marchandises interdites", // nota 434 V28
      'leggi': "Lire", // nota 434 V28
      'paga_con_carta': "Payer par carte", // nota 434 V28
      'ospite_solo_carta': "Sans compte, on paie uniquement par carte. L'expédition part après le paiement.", // nota 434 V28
      'ospite_pagata': "Paiement réussi. L'expédition {n} est en cours de traitement : nous vous enverrons l'étiquette par email dès qu'elle sera prête.", // nota 434 V28
      'ospite_non_pagata': "Paiement non finalisé : l'expédition ne part pas. Vous pouvez réessayer.", // nota 434 V28
      'proponi_account': "Voulez-vous enregistrer vos données pour la prochaine fois ? Créez un compte : ce n'est pas obligatoire.", // nota 434 V28
      'crea_account': "Créer un compte", // nota 434 V28
      'no_grazie': "Non, merci", // nota 434 V28
      'scegli_come_creare_account': "Choisissez ci-dessous comment créer le compte : Google, Apple ou email", // nota 434 V28
      'ospite_fuori_ue': "Sans compte, hors de l'Union européenne on n'expédie que des documents : la marchandise demande des données douanières, inscrivez-vous ou connectez-vous.", // nota 434 V28
      'completa_dati_titolo': "Complétez vos données", // nota 434 V28
      'completa_dati_testo': "C'est votre premier accès : les données ci-dessous sont facultatives. Après l'envoi, le compte attend l'approbation ; en attendant vous pouvez expédier sans compte.", // nota 434 V50 V56
      'errore_in_attesa_approvazione': "Votre compte est en attente d'approbation. En attendant vous pouvez expédier sans compte", // nota 434 V28
      'gia_cliente_domanda': "Êtes-vous déjà client ?", // nota 478 V3
      'gia_cliente_testo': "Nous ne trouvons aucun client avec l'email de ce compte. Si vous êtes déjà client, associez votre compte avec email et mot de passe ; si vous êtes nouveau, nous préparons votre demande d'accès.", // nota 478 V3
      'gia_cliente_testo_apple': "Vous avez choisi de masquer votre email à Apple, nous ne pouvons donc pas vous reconnaître. Si vous êtes déjà client, associez votre compte avec email et mot de passe ; si vous êtes nouveau, nous préparons votre demande d'accès.", // nota 478 V3
      'gia_cliente_si': "Oui, associer", // nota 478 V3
      'gia_cliente_no': "Non, je suis nouveau", // nota 478 V3
      'proposta_collega': "Voulez-vous vous connecter d'un geste la prochaine fois ? Associez votre compte Google ou Apple.", // nota 478 V3
      'proposta_collega_google': "Voulez-vous vous connecter d'un geste la prochaine fois ? Associez votre compte Google.", // nota 478 V3
      'collega_google': "Associer Google", // nota 478 V3
      'collega_apple': "Associer Apple", // nota 478 V3
      'collegamento_fatto': "C'est fait : la prochaine fois vous pourrez vous connecter d'un geste", // nota 478 V3
      'errore_gia_collegato': "Ce compte est déjà associé à un autre client", // nota 478 V3
      'errore_gia_in_attesa': "Votre demande est déjà en attente d'approbation", // nota 478 V3
      'inquadra_codice': "Scannez le code", // nota 434 V28
      'inquadra_codice_testo': "Cadrez le QR de Doc's & Parcels ou le code-barres de l'étiquette du transporteur", // nota 434 V28
      'fotocamera_negata': "Pour lire le code, autorisez l'appareil photo dans les réglages du téléphone", // nota 434 V28
      'prenota_nuovo_ritiro': "Réserver un nouvel enlèvement", // nota 434 V29
      'i_tuoi_ritiri': "Vos enlèvements", // nota 434 V29
      'copertura_solo_fuori_ue': "Uniquement pour les envois hors de l'Union européenne", // nota 434 V29
      // nota 434 V50 V35: preventivo e nuova spedizione
      'peso_kg_breve': 'Poids kg',
      'lung_cm': 'Long. cm',
      'larg_cm': 'Larg. cm',
      'alt_cm': 'Haut. cm',
      // nota 643: misura della scatola con la fotocamera
      'misura': "Mesurer",
      'misura_titolo': "Mesurer le carton",
      'misura_fotocamera': "Pour mesurer, autorisez l'appareil photo dans les réglages du téléphone, ou saisissez les mesures", // nota 658
      'misura_passo1': "Visez un angle du bas, là où le carton touche la surface, et touchez +",
      'misura_passo2': "Suivez le bord du bas jusqu'à l'angle suivant et touchez +",
      'misura_passo3': "Tournez l'angle : suivez l'autre bord du bas jusqu'au bout et touchez +",
      'misura_passo4': "Montez maintenant le long de l'arête jusqu'en haut et touchez +",
      'misura_vicino': "Vous êtes trop près : éloignez un peu le téléphone",
      'misura_lontano': "Vous êtes trop loin : approchez-vous du carton",
      'misura_dall_alto': "Regardez le carton d'un peu plus haut",
      'misura_di_lato': "Pour la hauteur, regardez le carton de côté, pas du dessus",
      'misura_spigolo': "Visez l'arête qui monte depuis le dernier angle",
      'misura_squadra': "Suivez le bord à angle droit du précédent",
      'misura_spostati': "Déplacez le viseur jusqu'à l'angle suivant",
      'misura_non_riesco': "Je n'arrive pas à mesurer ici : essayez avec plus de lumière ou saisissez les mesures à la main",
      'misura_non_supportata': "Ce téléphone ne peut pas mesurer avec l'appareil photo : saisissez les mesures à la main",
      'misura_segna': "Marquer l'angle",
      'misura_indietro': "Retirer le dernier angle",
      'misura_scrivi': "Saisissez les mesures",
      'misura_torna': "Appareil photo",
      'misura_muovi': "Déplacez lentement le téléphone autour du carton",
      'misura_trovate': "Mesures trouvées",
      'misura_lunghezza': "Longueur",
      'misura_larghezza': "Largeur",
      'misura_altezza': "Hauteur",
      'misura_usa': "Utiliser ces mesures",
      'misura_rifai': "Refaire",
      'misura_correggi': "Vérifiez les mesures : de 1 à 400 cm",
      'misura_installa': "Installez le service de réalité augmentée et revenez ici",
      'misura_non_riuscita': "La mesure n'a pas fonctionné sur ce téléphone. Saisissez les mesures à la main",
      'tariffa': 'Tarif',
      'spedizione_senza_ritiro': 'Envoi créé sans enlèvement',
      'spedizione_numero': 'Envoi {n}',
      'peso_e_misure': "Poids et dimensions", // nota 434 V29
      'dogana_titolo': "Douane", // nota 434 V29
      'dogana_spiegazione': "Hors de l'Union européenne la marchandise doit être déclarée : avec ces données nous préparons la facture pro forma pour la douane.", // nota 434 V29
      'dogana_motivo': "Motif de l'exportation", // nota 434 V29
      'dogana_articolo': "Article", // nota 434 V29
      'dogana_togli_articolo': "Retirer l'article", // nota 434 V29
      'dogana_descrizione': "Description de l'article", // nota 434 V29
      'dogana_quantita': "Quantité", // nota 434 V29
      'dogana_valore_unitario': "Valeur unitaire €", // nota 434 V29
      'dogana_hs': "Code SH", // nota 434 V29
      'dogana_origine': "Pays d'origine", // nota 434 V29
      'dogana_aggiungi_articolo': "Ajouter un article", // nota 434 V29
      'dogana_totale': "Valeur totale", // nota 434 V29
      'registrazione_testo': "Pour vous inscrire, l'e-mail suffit : les autres données sont facultatives. Nous examinons la demande et vous écrivons dès que le compte est actif. En attendant vous pouvez expédier avec «Expédier maintenant».", // nota 434 V50 V56
      'prima_documenti_o_merce': "Choisissez d'abord Documents ou Marchandise", // nota 434 V31
      'errore_generico': "Une erreur s'est produite, réessayez",
    },
    'de': {
      'contatti': 'Kontakte', // 24.11.26
      'notifiche': 'Benachrichtigungen', // nota 392 V2
      'segna_tutte_lette': 'Alle als gelesen markieren',
      'tastiera_fine': 'Fertig',
      'nessuna_notifica': 'Keine Benachrichtigungen',
      'x_di_y': '{x} von {y}', // nota 550
      'spedisci_a_contatto': 'An diese Adresse senden',
      'ricevi_da_contatto': 'Von dieser Adresse empfangen', // nota 434 V50 V35
      'account_sezione': 'Konto', // nota 434 V50 V35
      'codice_iva': 'MwSt.-Code', // nota 434 V50 V35
      'stato_bozza': 'Entwurf', // nota 390
      'domanda_biometria': 'Möchten Sie beim nächsten Mal Face ID oder Ihren Fingerabdruck zum Anmelden verwenden?',
      'motivo_sblocco': "Entsperren, um Doc's & Parcels zu öffnen",
      'sblocco_titolo': 'Bestätigung erforderlich',
      'sblocco_suggerimento': 'Bestätigen Sie Ihre Identität',
      'annulla': 'Abbrechen',
      // Nota 538 V2: assistenza remota nell'app
      'assistenza_remota': 'Fernhilfe',
      'assistenza_richiedi': 'Fernhilfe anfordern',
      'assistenza_detta': 'Nennen Sie diesen Code dem Mitarbeiter am Telefon: Er kann dann Ihre App sehen, um Ihnen zu helfen.',
      'assistenza_chiede': '{operatore} möchte Ihre App sehen, um Ihnen zu helfen. Wenn Sie mit ihm telefonieren, nennen Sie ihm diesen Code.',
      'assistenza_solo_app': 'Er sieht nur diese App, nie andere. Passwörter und Kartendaten bleiben verdeckt.',
      'assistenza_rifiuta': 'Ablehnen',
      'assistenza_in_corso': 'Fernhilfe mit {operatore}',
      'assistenza_non_riuscita': 'Fernhilfe konnte nicht angefordert werden, bitte erneut versuchen',
      'sblocca': 'Entsperren',
      'usa_password': 'Mit email und Passwort anmelden',
      'email': 'email oder Benutzername',
      'password': 'Passwort',
      'entra': 'Anmelden',
      'esci': 'Abmelden',
      'conferma_uscita': 'Möchten Sie sich auf diesem Telefon von der App abmelden?',
      'si': 'Ja',
      'no': 'Nein',
      'ciao': 'Hallo',
      'codice_cliente': 'Kundennummer',
      'saldo': 'Verfügbares Guthaben',
      'saldo_non_attivo': 'Prepaid-Guthaben nicht aktiv',
      'aggiorna': 'Aktualisieren',
      'nuova_spedizione': 'Neue Sendung',
      // 23.11.26: scritte brevi delle voci della home
      'home_spedizione': 'Sendung',
      'home_spedisci': 'Versenden', // nota 641 V2
      'home_calcola': 'Berechnen',
      'lettera_vettura': 'Frachtbrief',
      'peso_totale': 'Gesamtgewicht',
      'peso_reale': 'Gewicht', // nota 434 V50 V41 V2
      'dimensioni': 'Maße',
      'peso_dimensioni': 'Gewicht und Maße',
      'mittente': 'Absender',
      'destinatario': 'Empfänger',
      'colli_titolo': 'Packstücke',
      'servizio': 'Service',
      'ritiro': 'Abholung',
      'riepilogo': 'Zusammenfassung',
      'avanti': 'Weiter',
      'indietro': 'Zurück',
      'invia_richiesta': 'Anfrage senden',
      'scegli_da_rubrica': 'Aus dem Adressbuch wählen',
      'cerca_rubrica': 'Im Adressbuch suchen',
      'rubrica_vuota': 'Kein Kontakt gefunden',
      'salva_in_rubrica': 'Im Adressbuch speichern',
      'rubrica_non_salvata': 'Kontakt nicht im Adressbuch gespeichert',
      'societa': 'Firma',
      'nome': 'Name',
      'indirizzo': 'Adresse',
      'provincia': 'Prov.',
      'telefono': 'Telefon',
      'email_campo': 'email',
      'cap_citta_errore': "Die Postleitzahl {cap} passt nicht zu {citta}: bitte korrigieren",
      'provincia_non_riconosciuta': "Provinz «{p}» nicht erkannt: bitte das Kürzel mit 2 Buchstaben eingeben (z. B. RM)",
      'cellulare_dest_non_valido': 'Die Handynummer des Empfängers {numero} ist ungültig: bitte korrigieren, um fortzufahren.',
      'cellulare_bordo_dest': 'Ungültige Handynummer des Empfängers',
      'cellulare_mitt_non_valido': 'Die Handynummer des Absenders {numero} ist ungültig: bitte korrigieren, um fortzufahren.',
      'cellulare_bordo_mitt': 'Ungültige Handynummer des Absenders',
      'cellulare_nove_cifre': 'Sind Sie sicher, dass die Handynummer 9 Ziffern hat? Angegebene Nummer: {numero}.',
      'si_e_questo': 'Ja, stimmt',
      'no_correggo': 'Nein, ich korrigiere',
      'manca_civico': "Die Hausnummer fehlt: fügen Sie sie nach der Straße hinzu (oder schreiben Sie snc, falls es keine gibt)",
      'imballaggio': 'Verpackung',
      'descrizione_contenuto': 'Inhaltsbeschreibung',
      'destinatario_e': 'Der Empfänger ist',
      'azienda': 'Ein Unternehmen',
      'privato': 'Eine Privatperson',
      'fuori_ue_dal_sito': 'Warensendungen außerhalb der Europäischen Union brauchen Zolldaten: bitte am Computer abschließen',
      'scegli_servizio': "Wählen Sie einen Service",
      'punto_partenza': 'Autorisierte Abgabestelle', // nota 464 V7
      'punto_arrivo': 'Autorisierte Zustellstelle', // nota 464 V7
      'scegli_punto': "Wählen Sie die Stelle für diesen Service",
      'etichetta_home_point': "Zustellung an eine autorisierte Stelle", // nota 461 V3
      'etichetta_domicilio': 'Zustellung an die Haustür', // nota 464 V7
      'etichetta_point_home': "Abgabe an einer autorisierten Stelle", // nota 461 V3
      'etichetta_point_point': "Abgabe und Zustellung an einer autorisierten Stelle", // nota 461 V3
      'togli_punto': "Punkt entfernen", // nota 461 V3
      'cambia_punto': "Ändern", // nota 462 V2
      'profilo_sola_lettura': "Demo-Profil: Sie können es ansehen, aber nicht ändern.", // nota 532
      'punto_tolto_servizio': "Der gewählte Punkt wurde entfernt: Dieser Service liefert an die Adresse des Empfängers.", // nota 510 V27
      'punto_non_valido': "Der gewählte Punkt ist mit diesem Service oder den neuen Daten nicht mehr verfügbar: Wählen Sie einen anderen.", // nota 461 V3
      'servizio_preventivo_non_disponibile': "Der im Angebot gewählte Service ist mit diesen Daten nicht verfügbar: Wählen Sie einen anderen Service.", // nota 530
      'prezzo_ricalcolato': "Der Preis wurde mit Ihren Angaben neu berechnet: Prüfen Sie den Gesamtbetrag und tippen Sie erneut auf Senden.", // nota 530
      'nessun_punto': 'Keine Stelle für diesen Service verfügbar',
      'data_spedizione': 'Versanddatum',
      'vuoi_ritiro': "Möchten Sie, dass wir das Paket abholen?",
      'senza_ritiro_testo': "Sie bringen das Paket zum Kurier oder zur gewählten Stelle",
      'avviso_ore_11': "Anfragen nach 11 Uhr gehen auf den nächsten Werktag über", // nota 436 V2
      'porta_al_punto': "Sie bringen das Paket zur autorisierten Abgabestelle:", // nota 464 V7
      'scegli_ritiro': "Wählen Sie, ob Sie eine Abholung möchten",
      'giorno_ritiro': 'Abholtag',
      'limite_ritiro': 'Die Abholung kann höchstens 4 Werktage im Voraus gebucht werden',
      'mattino_dalle': 'Vormittag von',
      'pomeriggio_dalle': 'Nachmittag von',
      'alle': 'Bis',
      'pronti_dalle': 'Bereit ab',
      'punto_ritiro': 'Abholpunkt',
      'note_ritiro': 'Abholhinweise',
      // nota 434 V50 V35: fatture e ritiri
      'ritiri_presso': 'Abholung bei',
      'ritiri_peso_totale': 'Gesamtgewicht',
      'ritiri_peso_dimensioni': 'Gewicht und Maße',
      'fatture_imponibile': 'Nettobetrag',
      'fatture_non_imponibile': 'Nicht steuerbar', // nota 434 V50 V46
      'fatture_scarica_pdf': 'PDF herunterladen',
      'fatture_pagamento': 'Zahlung',
      'totale': 'Summe',
      'come_paghi': 'Zahlung',
      'paga_credito': 'Guthaben',
      'credito_residuo': 'Verfügbares Guthaben',
      'paga_carta': 'Karte',
      'paga_bonifico': 'Überweisung',
      'scegli_pagamento': "Wählen Sie, wie Sie zahlen möchten",
      'spedizione_inviata': 'Anfrage gesendet: Sendung {n}',
      'pagamento_carta': 'Kartenzahlung',
      'pagamento_riuscito': 'Zahlung erfolgreich: Sendung {n} gesendet',
      'pagamento_non_riuscito': 'Zahlung fehlgeschlagen',
      'pagamento_non_completato': 'Zahlung nicht abgeschlossen',
      'pagamento_riprova_testo': "Die Sendung wartet auf die Zahlung. Sie können es jetzt erneut versuchen oder zum Entwurf zurückkehren und später zahlen.",
      'riprova': 'Erneut versuchen',
      'torna_alla_bozza': 'Zurück zum Entwurf',
      'pagamento_annullato_bozza': "Die Sendung ist wieder bei den Entwürfen: Sie finden sie auch im Kundenbereich der Website",
      'bonifico_testo': "Um die Zahlung abzuschließen, tätigen Sie bitte eine Überweisung mit diesen Daten:",
      'banca': 'Bank',
      'intestato_a': 'Kontoinhaber',
      'importo': 'Betrag',
      'causale': 'Verwendungszweck',
      'copia': 'Kopieren',
      'ok': 'Ok',
      'preventivo_veloce': 'Angebot',
      'partenza': 'Abholung',
      'arrivo': 'Zustellung',
      'nazione': 'Land',
      'cap': 'PLZ',
      'citta': 'Stadt',
      'cerca_nazione': 'Land suchen',
      'nessuna_nazione': 'Kein Land gefunden',
      'documenti': 'Dokumente',
      'in_lavorazione': 'In Bearbeitung',
      'in_richiesta': 'Angefragt', // nota 652: come il sito
      'merce': 'Ware',
      'collo': 'Packstück',
      'peso_kg': 'Gewicht (kg)',
      'lunghezza_cm': 'Länge',
      'larghezza_cm': 'Breite',
      'altezza_cm': 'Höhe',
      'aggiungi_collo': 'Packstück hinzufügen',
      'togli_collo': 'Packstück entfernen',
      'calcola': 'Berechnen',
      'tariffe': 'Tarife',
      'iva_inclusa': 'inkl. MwSt.',
      'area_remota': 'Abgelegenes Gebiet', // nota 457 V3
      'picco_stagionale': 'Hochsaisonzuschlag', // nota 561
      'errore_campi_mancanti': "Füllen Sie die rot markierten Felder aus",
      'errore_nessuna_tariffa': 'Keine Tarife für diese Strecke',
      'errore_documenti_oltre_peso': 'Dokumente dürfen höchstens 2,5 kg wiegen: wählen Sie Ware',
      'le_mie_spedizioni': 'Meine Sendungen',
      'filtro_tutte': 'Alle',
      'filtro_transito': 'Unterwegs',
      'filtro_consegnate': 'Zugestellt',
      'filtro_bozze': 'Entwürfe',
      'cerca_spedizione': 'Suche nach MOS, AWB, Empfänger oder Stadt',
      'filtro_data': 'Nach Datum filtern',
      'torna_su': 'Nach oben',
      'togli_date': 'Daten entfernen',
      'nessuna_spedizione': 'Keine Sendungen',
      'da_completare_sul_sito': 'Diese Sendung muss auf der Website im Kundenbereich vervollständigt werden.',
      'chiudi': 'Schließen',
      'spedizione_non_trovata': 'Sendung nicht gefunden',
      'tracciamento': 'Sendungsverfolgung',
      'nessun_passaggio': 'Noch keine Ereignisse',
      'documenti_spedizione': 'Dokumente',
      'nessun_documento': 'Keine Dokumente verfügbar',
      'doc_etichetta': 'Etikett',
      'doc_proforma': 'Proformarechnung',
      'doc_reso': 'QR-Code für die Rücksendung',
      'doc_allegato': 'Anhang',
      'documento_non_disponibile': 'Dokument nicht verfügbar',
      'documento_non_apribile': 'Das Dokument kann auf diesem Telefon nicht geöffnet werden',
      'solo_mittente': 'Diese Sendung bezahlt ein anderer Kunde: Sie sehen sie als Absender, nur zum Lesen.',
      'invia_etichetta_mittente': 'Etikett an den Absender senden',
      'invia_per_email': 'Per email',
      'email_mittente': 'email des Absenders',
      'invia': 'Senden',
      'email_non_valida': 'Geben Sie eine gültige email-Adresse ein',
      'etichetta_inviata': 'Etikett gesendet',
      'pagamenti_fatture': 'Rechnungen und Zahlungen',
      'da_pagare': 'Zu zahlen',
      'fatture': 'Rechnungen',
      'credito': 'Guthaben',
      'metodo_credito': 'Mit dem Prepaid-Guthaben',
      'metodo_carta': 'Mit Karte',
      'metodo_bonifico': 'Per Überweisung',
      'pagamento_ok': 'Zahlung erfolgreich',
      'paga_con_bonifico': 'Per Überweisung zahlen',
      'pagato_col_credito': 'Mit dem Prepaid-Guthaben bezahlt',
      'paga_entro': 'Zahlen bis',
      'paga': 'Zahlen',
      // nota 434 V7
      'calcola_preventivo': 'Angebot berechnen',
      'traccia_spedizione': 'Sendung verfolgen',
      'traccia_numero': 'AWB- oder MOS-Nummer',
      'traccia': 'Verfolgen',
      'traccia_non_trovata': 'Keine Sendung mit dieser Nummer',
      'traccia_troppe_ricerche': 'Zu viele Suchen: versuchen Sie es in einigen Minuten erneut',
      'traccia_numero_non_valido': 'Geben Sie eine gültige AWB- oder MOS-Nummer ein',
      'traccia_corriere_non_risponde': 'Der Kurier antwortet nicht: die Schritte sind möglicherweise nicht aktuell',
      'consegnata_il': 'Zugestellt am',
      'consegna_prevista': 'Voraussichtliche Zustellung',
      'registrati_per_spedire': 'Registrieren Sie sich, um zu versenden',
      'accedi': 'Anmelden',
      'prezzi_pubblici': 'Öffentliche Preisliste: melden Sie sich mit Ihrem Konto an, um Ihre Preise zu sehen.',
      'parola_elimina': 'löschen',
      'elimina_scrivi_parola': 'Letzte Bestätigung: geben Sie «{parola}» ein, um Ihr Konto zu löschen.',
      // nota 434 V6
      'non_hai_account': 'Sie haben noch kein Konto?',
      'registrati': 'Registrieren',
      'misure': 'Maße',
      'contenuto': 'Inhalt',
      'orari_ritiro': 'Abholzeiten',
      'orario_dalle_alle': 'Die Uhrzeit «von» muss vor der Uhrzeit «bis» liegen',
      'fuori_ue_avviso': "Ziel außerhalb der Europäischen Union: Für Waren fragen wir die Zolldaten zusammen mit den Packstücken ab", // nota 434 V29
      'copertura_documenti': 'Dokumente versichern', // nota 434 V29
      'assicurazione_costo': 'Sie kostet {percentuale} des Werts, mindestens {minimo}. Lassen Sie das Feld leer, wenn Sie keine Versicherung möchten.',
      'elim_conferma_riserva': 'Möchten Sie die Löschung dieser Sendung beantragen? Die Agentur bestätigt sie.',
      'elim_richiesta_inviata_riserva': 'Anfrage gesendet: die Agentur löscht die Sendung und benachrichtigt Sie.',
      'stato_richiesta_elim': 'Löschung beantragt', // nota 652
      'copiato': 'Kopiert',
      'apri_mappa': 'Karte öffnen',
      'fattura': 'Rechnung',
      'scadenza': 'Fälligkeit',
      'filtro_fatture_tutte': 'Alle',
      'filtro_fatture_da_pagare': 'Zu zahlen',
      'filtro_fatture_pagate': 'Bezahlt',
      'nessuna_fattura': 'Keine Rechnungen',
      'nota_credito': 'Gutschrift',
      'fattura_pagata': 'Bezahlt',
      'fattura_scaduta': 'Überfällig',
      'fattura_da_pagare': 'Zu zahlen',
      'data': 'Datum',
      'pagata_il': 'Bezahlt am',
      'acconti': 'Anzahlungen',
      'righe_fattura': 'Details',
      'apri_pdf': 'PDF öffnen',
      'ricarica_credito': 'Guthaben aufladen',
      'ricarica_minima': 'Die Mindestaufladung beträgt € 10,00',
      'ricarica_in_attesa': 'Die Aufladung erscheint im Guthaben, sobald unser Büro sie verbucht hat.',
      'soglia_credito': 'Benachrichtigen unter',
      'mov_ricarica': 'Aufladung',
      'mov_storno': 'Storno',
      'mov_impegno': 'Angefragt',
      'mov_spedizione': 'Sendung',
      'mov_addebito': 'Belastung',
      'ricariche': 'Aufladungen',
      'costo_spedizione': 'Versandkosten',
      'invia_etichetta': 'Etikett senden',
      'invia_etichetta_testo': "Wählen Sie, wie das Etikett zum Ausdrucken und Aufkleben gesendet wird.",
      'whatsapp': 'WhatsApp',
      'numero_whatsapp': 'WhatsApp-Nummer',
      'apri_whatsapp': 'WhatsApp öffnen',
      // Nota 527: condividere il tracciamento
      'condividi': 'Teilen',
      'condividi_tracciamento_testo': 'Wähle, wie du die Sendungsverfolgung teilst: Die Nachricht ist schon geschrieben, du wählst den Empfänger.',
      'numero_tracciamento': 'Sendungsnummer',
      'segui_spedizione': 'Sendung verfolgen',
      'oggetto_tracciamento': 'Sendungsverfolgung',
      'soglia_avviso': 'Warnschwelle',
      'notifica_soglia': 'Schwellenhinweis',
      'in_piu': 'mehr',
      'accesso_biometrico': 'Mit Face ID oder Fingerabdruck anmelden',
      'biometria_non_disponibile': "Face ID oder Fingerabdruck sind auf diesem Telefon nicht aktiv: prüfen Sie die Telefoneinstellungen",
      'biometria_non_riuscita': 'Entsperren fehlgeschlagen',
      'spedisci': 'Versenden',
      'doc_etichetta_breve': 'Etikett',
      'soglia_spiegazione': "Wenn Ihr Guthaben unter diesen Betrag fällt, senden wir Ihnen einen Hinweis, damit Sie rechtzeitig aufladen können.",
      'prenota_ritiro': 'Abholung buchen',
      'ritiri': "Abholungen",
      'nessun_ritiro': "Keine Abholungen",
      'vettore': "Frachtführer",
      'rit_prenotato': "Gebucht",
      'rit_da_prenotare': "Angefragt",
      'rit_annullato': "Storniert",
      'ritiro_duplicato': "Für dieselbe Adresse und denselben Tag gibt es bereits eine Abholung.",
      'indirizzo_ritiro': 'Abholadresse',
      'corriere_ritiro': 'Kurier',
      'chiedi_ritiro': 'Abholung anfragen',
      'ritiro_richiesto': 'Abholanfrage gesendet',
      'tipologia': 'Art',
      'formato_cap': 'Postleitzahl-Format',
      'cap_non_trovato': 'Postleitzahl für diese Stadt nicht gefunden, bitte prüfen', // nota 725 V3 (avviso, non blocca)
      'cap_incompleto': 'Postleitzahl unvollständig, bitte prüfen', // nota 725 V3 (blocca)
      'formato_cap_assente': 'Format nicht angegeben',
      'esempio': 'Beispiel',
      'pulisci_campi': 'Felder leeren',
      'inverti': 'Start und Ziel tauschen',
      'ultime_spedizioni': 'Letzte Sendungen',
      // nota 434 V50 V33: box e card della home
      'home_da': 'Von',
      'home_a': 'An',
      'misure_sicuro': 'Stimmen die Maße? Dieser Karton hat ein Volumengewicht von {kg} kg',
      'correggi': 'Korrigieren',
      'prenotazione_ritiro': 'Buchung',
      'stato': 'Status',
      'movimenti': 'Bewegungen',
      'nessun_movimento': 'Keine Bewegungen',
      'il_mio_profilo': 'Mein Profil',
      'il_mio_account': 'Mein Konto',
      'la_mia_scheda': 'Meine Daten',
      'cognome': 'Nachname',
      'nome_utente': 'Benutzername',
      'registrato_il': 'Registriert am',
      'ultimo_accesso': 'Letzte Anmeldung',
      'modifica': 'Bearbeiten',
      'salva': 'Speichern',
      'salvato': 'Gespeichert',
      'elimina': 'Löschen',
      'cambia_password': 'Passwort ändern',
      'password_attuale': 'Aktuelles Passwort',
      'password_nuova': 'Neues Passwort',
      'password_conferma': 'Neues Passwort wiederholen',
      'password_regola': 'Mindestens 8 Zeichen, anders als das aktuelle.',
      'password_cambiata': 'Passwort geändert',
      'scegli_foto': 'Foto auswählen',
      'scatta_foto': 'Foto aufnehmen',
      'togli_foto': 'Foto entfernen',
      'foto_non_caricata': 'Foto nicht hochgeladen, bitte erneut versuchen',
      'elimina_account': 'Konto löschen',
      'elimina_account_testo': 'Das Konto wird sofort gelöscht: wir löschen Name, email, Telefon, Passwort und gespeicherte Karten und Adressbuch, und Sie können sich nicht mehr anmelden. Erhalten bleiben die Sendungen, die Rechnungen und die Firmendaten, die wir gesetzlich aufbewahren müssen. Geben Sie zur Bestätigung das Passwort ein.',
      'indirizzo_operativo': 'Betriebsadresse',
      'ritiro_abituale': 'Abholung',
      'dati_fiscali': 'Steuerdaten',
      'dati_fiscali_dal_sito': 'Firmensitz, PEC und SDI werden auf der Website geändert; USt-IdNr., Steuernummer und EORI ändert unser Büro.',
      'eori_attivo': 'Aktiv',
      'eori_non_attivo': 'Nicht aktiv',
      'sede_legale': 'Firmensitz',
      'partita_iva': 'USt-IdNr.',
      'codice_fiscale': 'Steuernummer',
      'condizioni': 'Konditionen',
      'termini_pagamento': 'Zahlungsbedingungen',
      'assicurazione': 'Versicherung',
      'contrassegno': 'Nachnahme',
      'minimo': 'mindestens',
      'supplemento_residenziale': 'Privatadresse',
      'supplemento_carburante': 'Treibstoff',
      'rubrica': 'Adressbuch',
      'apri_rubrica': 'Adressbuch öffnen',
      'nuovo_contatto': 'Neuer Kontakt',
      'contatto': 'Kontakt',
      'conferma_elimina_contatto': 'Möchten Sie diesen Kontakt aus dem Adressbuch löschen?',
      'conferma_elimina_bozza': 'Möchten Sie diesen Entwurf löschen?',
      'referente': 'Ansprechpartner',
      'indirizzo_2': 'Adresszusatz',
      'prov': 'Prov.',
      'mattino': 'Vormittag',
      'pomeriggio': 'Nachmittag',
      'dalle': 'von',
      'lingua': 'Sprache',
      'lingua_it': 'Italiano',
      'lingua_en': 'English',
      'lingua_es': 'Español',
      'lingua_fr': 'Français',
      'lingua_de': 'Deutsch',
      'home': 'Start',
      'spedizioni': 'Sendungen',
      'aspetto': 'Darstellung',
      'tema_automatico': 'Automatisch',
      'tema_chiaro': 'Hell',
      'tema_scuro': 'Dunkel',
      'ciao_accesso': 'Hallo',
      'non_apribile': 'Öffnen nicht möglich, bitte erneut versuchen',
      // Nota 373 V37: password dimenticata
      'password_dimenticata': 'Passwort vergessen?',
      // Nota 373 V41: accedi con Google
      'accedi_google': "Mit Google anmelden",
      'oppure': "oder",
      'collega_titolo': "Konto verknüpfen",
      'collega_spiegazione': "Dieses Google-Konto ist noch nicht mit Doc's & Parcels verknüpft. Geben Sie einmalig die email (oder den Benutzernamen) und das Passwort Ihres Kontos ein: beim nächsten Mal melden Sie sich mit Google an.",
      'collega_conferma': "Verknüpfen und anmelden",
      'google_non_disponibile': "Die Anmeldung mit Google ist auf diesem Telefon nicht verfügbar",
      'errore_google_non_valido': "Anmeldung mit Google fehlgeschlagen, bitte erneut versuchen",
      'errore_da_collegare': "Konto verknüpfen",
      // Nota 373 V43: accedi con Apple
      'accedi_apple': "Mit Apple anmelden",
      'apple_non_disponibile': "Die Anmeldung mit Apple ist auf diesem Telefon nicht verfügbar",
      'errore_apple_non_valido': "Anmeldung mit Apple fehlgeschlagen, bitte erneut versuchen",
      'collega_spiegazione_apple': "Diese Apple-ID ist noch nicht mit Doc's & Parcels verknüpft (das passiert auch, wenn Sie Ihre email verborgen haben). Geben Sie einmalig die email (oder den Benutzernamen) und das Passwort Ihres Kontos ein: beim nächsten Mal melden Sie sich mit Apple an.",
      'elimina_account_testo_apple': 'Das Konto wird sofort gelöscht: wir löschen Name, email, Telefon und gespeicherte Karten und Adressbuch, entfernen die Verknüpfung mit Ihrer Apple-ID, und Sie können sich nicht mehr anmelden. Erhalten bleiben die Sendungen, die Rechnungen und die Firmendaten, die wir gesetzlich aufbewahren müssen. Zur Bestätigung bitten wir Sie, sich erneut mit Apple anzumelden.',
      'elimina_account_testo_google': 'Das Konto wird sofort gelöscht: wir löschen Name, email, Telefon und gespeicherte Karten und Adressbuch, und Sie können sich nicht mehr anmelden. Erhalten bleiben die Sendungen, die Rechnungen und die Firmendaten, die wir gesetzlich aufbewahren müssen. Zur Bestätigung bitten wir Sie, sich erneut mit Google anzumelden.',
      'recupero_titolo': 'Passwort vergessen',
      'recupero_spiegazione': 'Geben Sie die email Ihres Kontos ein: wir senden Ihnen einen Link, um ein neues Passwort zu wählen.',
      'recupero_email': 'email',
      'recupero_invia': 'Link senden',
      'recupero_inviato': "Wenn die email registriert ist, haben wir Ihnen geschrieben: der Link gilt 1 Stunde. Prüfen Sie auch den Spam-Ordner.",
      'recupero_torna': 'Zurück zur Anmeldung',
      'recupero_email_non_valida': "Geben Sie eine gültige email ein",
      'errore_credenziali_errate': 'email oder Passwort falsch',
      'errore_dati_mancanti': 'Geben Sie Ihre email oder Ihren Benutzernamen und das Passwort ein',
      'errore_account_non_attivo': 'Das Konto ist nicht aktiv',
      'errore_solo_clienti': 'Die App ist vorerst nur für Kunden',
      'errore_app_senza_area_staff': "Diese Version der App ist nur für Kunden. Mitarbeiter benötigen die App mit dem Mitarbeiterbereich.",
      'errore_app_disattivata': "Die App ist für Ihr Konto nicht aktiv. Die Website funktioniert wie gewohnt: Zum Reaktivieren wenden Sie sich an Doc's & Parcels.",
      'errore_genera_non_permesso': 'In der App können Sie keine Sendungen erstellen',
      'errore_troppe_richieste': 'Zu viele Versuche, versuchen Sie es in einigen Minuten erneut',
      'errore_chiave_non_valida': 'Zugang abgelaufen: bitte erneut anmelden',
      'errore_servizio_non_disponibile': 'Dienst nicht verfügbar, bitte erneut versuchen',
      'errore_rete': 'Keine Verbindung: prüfen Sie das Internet und versuchen Sie es erneut',
      'profilo': 'Profil', // nota 434 V20
      'fatture_da_pagare_titolo': 'Offene Rechnungen', // nota 434 V20
      'ingresso_titolo': 'Versand in Italien und weltweit', // nota 434 V20
      'ingresso_sotto': 'Ein Angebot in Sekunden und die Verfolgung Ihrer Sendungen.', // nota 434 V20
      'awb_o_mos': 'AWB oder MOS', // nota 434 V20
      'preventivo_sotto': 'Der Preis in Sekunden', // nota 434 V20
      'registrati_sotto': 'Reservierte Preise, Adressbuch, Rechnungen und Verlauf', // nota 434 V20
      'accedi_o_crea': 'Anmelden oder Konto erstellen', // nota 434 V20
      'accedi_email': 'Mit E-Mail und Passwort anmelden', // nota 434 V20
      'menu_preventivo': 'Angebot', // nota 434 V20
      'servizi_disponibili': 'Verfügbare Dienste', // nota 434 V20
      'consegna_giorni': 'Zustellung in {n} Werktagen', // nota 434 V20
      'consegna_giorno': 'Zustellung in 1 Werktag', // nota 434 V20
      'valore_assicurato': 'Versicherter Wert', // nota 434 V20
      'iva': 'MwSt.', // nota 434 V20
      'tocca_tariffa': 'Tippen Sie auf einen Dienst, um ihn zu wählen', // nota 434 V20
      'nuovo_preventivo': 'Neues Angebot', // nota 434 V20
      'dati_password': 'Daten und Passwort', // nota 434 V21
      'aspetto_lingua': 'Darstellung und Sprache', // nota 434 V21
      'tema': 'Design', // nota 434 V21
      'scegli_notifiche': 'Benachrichtigungen auf dem Telefon', // nota 434 V21
      'notifiche_telefono': 'Benachrichtigungen erhalten', // nota 434 V21
      'notifiche_telefono_testo': 'Sendungen, Abholungen, Guthaben und Rechnungen auf diesem Telefon', // nota 434 V21
      'notif_tabella_sotto': 'Wählen Sie, was Sie per email und was in der Glocke der Website und in der App erhalten', // nota 567 V3
      'notif_per_email': 'email',
      'notif_nel_programma': 'Programm/App',
      'notif_riga_generazione': 'Erstellung',
      'notif_riga_generazione_testo': 'wenn die Sendung erstellt wird',
      'notif_riga_partita': 'Versendet',
      'notif_riga_partita_testo': 'wenn die Sendung abgeht',
      'notif_riga_consegnata': 'Zugestellt',
      'notif_riga_consegnata_testo': 'wenn die Sendung zugestellt ist',
      'notif_riga_alert': 'Hinweis',
      'notif_riga_alert_testo': 'Probleme und Sendungen, die man verfolgen sollte',
      'notif_riga_assistenza': 'Kundenservice',
      'notif_riga_assistenza_testo': 'wenn Ihr Eingreifen nötig ist',
      'privacy': 'Datenschutz', // nota 434 V21
      'condizioni_trasporto': 'Allgemeine Beförderungsbedingungen', // nota 434 V21
      'scegli_documenti_merce': 'Wählen Sie «Dokumente» oder «Ware»', // nota 434 V21
      'envelope_unico': 'Sie können nicht zwei Envelope oder ein Envelope mit anderer Verpackung versenden. Für mehrere Pakete wählen Sie Beutel.', // nota 434 V21
      'punti_ordinati': 'Nach Entfernung vom gewählten Ort sortiert', // nota 434 V21
      'info_home_point': "Der Kurier holt das Paket an Ihrer Adresse ab und liefert es an eine autorisierte Stelle.", // nota 464 V2
      'info_point_home': "Sie bringen das Paket zu einer autorisierten Stelle und der Kurier stellt es an der Adresse des Empfängers zu.", // nota 464 V2
      'info_point_point': "Sie bringen das Paket zu einer autorisierten Stelle und der Empfänger holt es an einer autorisierten Stelle ab.", // nota 464 V2
      'vedi_punti_vicini': 'Wo kann ich das Paket abgeben?', // nota 434 V21
      'punti_vicini': 'Kurierpunkte in Ihrer Nähe', // nota 434 V21
      'punti_vicini_nota': 'Nur eine Hilfe: Sie können es an jedem Punkt des Kuriers abgeben.', // nota 434 V21
      'aggiorna_contatto': 'Kontakt aktualisieren', // nota 434 V21
      'contatto_aggiornato': 'Kontakt im Adressbuch aktualisiert', // nota 434 V21
      'email_telefono_obbligatori': 'E-Mail und Telefon sind Pflichtfelder', // nota 434 V21
      'email_obbligatoria': "Die E-Mail ist ein Pflichtfeld", // nota 434 V50 V56
      'prezzo_azienda_privato': 'Der Preis kann sich zwischen Firma und Privat unterscheiden', // nota 434 V22
      'corriere_non_deciso': 'Der Kurier dieses Dienstes wird beim Erstellen der Sendung gewählt: Die Abgabepunkte sehen Sie danach.', // nota 434 V22
      'attenzione': "Achtung", // nota 434 V26
      'ritiro_ups_a_pagamento': "Achtung: Bei UPS ist die Abholung kostenpflichtig. Möchten Sie wirklich fortfahren?", // nota 434 V26
      'es_ritiro_ko': "Abholung beim Kurier nicht gebucht", // nota 434 V26
      'spedisci_ora': "Jetzt versenden", // nota 434 V28
      'spedisci_ora_sotto': "Auch ohne Konto, Zahlung mit Karte", // nota 434 V28
      'ospite_titolo': "Versenden", // nota 434 V28
      'facoltativo': "optional", // nota 434 V28
      'contenuto_cosa': "Was ist drin", // nota 434 V28
      'ritiro_domicilio': "Möchten Sie eine Abholung?", // nota 434 V28
      'colli': "Packstücke", // nota 434 V28
      'intestata_a': "Rechnung an", // nota 460
      'spedizioni_della_fattura': "Sendungen der Rechnung", // nota 460
      'una_spedizione': "1 Sendung", // nota 460
      'n_spedizioni': "{n} Sendungen", // nota 460
      'i_tuoi_dati': "Ihre Daten", // nota 434 V28
      'i_tuoi_dati_testo': "Für Beleg oder Rechnung. email und Telefon sind die des Absenders.", // nota 434 V28
      'codice_sdi': "SDI-Code", // nota 434 V28
      'accetto_privacy': "Ich habe die Datenschutzerklärung gelesen und akzeptiere sie", // nota 434 V28
      'accetto_condizioni': "Ich habe die allgemeinen Beförderungsbedingungen gelesen und akzeptiere sie", // nota 434 V28
      'dichiaro_contenuto': "Ich erkläre, dass der Inhalt der Angabe entspricht und ich keine verbotenen Waren versende", // nota 434 V28
      'leggi': "Lesen", // nota 434 V28
      'paga_con_carta': "Mit Karte bezahlen", // nota 434 V28
      'ospite_solo_carta': "Ohne Konto nur Kartenzahlung. Die Sendung geht nach der Zahlung los.", // nota 434 V28
      'ospite_pagata': "Zahlung erfolgreich. Die Sendung {n} wird bearbeitet: Wir senden Ihnen das Etikett per email, sobald es fertig ist.", // nota 434 V28
      'ospite_non_pagata': "Zahlung nicht abgeschlossen: Die Sendung wird nicht versendet. Sie können es erneut versuchen.", // nota 434 V28
      'proponi_account': "Möchten Sie Ihre Daten für das nächste Mal speichern? Erstellen Sie ein Konto: Es ist freiwillig.", // nota 434 V28
      'crea_account': "Konto erstellen", // nota 434 V28
      'no_grazie': "Nein, danke", // nota 434 V28
      'scegli_come_creare_account': "Wählen Sie unten, wie Sie das Konto erstellen: Google, Apple oder email", // nota 434 V28
      'ospite_fuori_ue': "Ohne Konto werden außerhalb der Europäischen Union nur Dokumente versendet: Waren brauchen Zolldaten, bitte registrieren oder anmelden.", // nota 434 V28
      'completa_dati_titolo': "Daten vervollständigen", // nota 434 V28
      'completa_dati_testo': "Dies ist Ihre erste Anmeldung: Die Daten unten sind freiwillig. Danach wartet das Konto auf Freigabe; bis dahin können Sie ohne Konto versenden.", // nota 434 V50 V56
      'errore_in_attesa_approvazione': "Ihr Konto wartet auf Freigabe. Bis dahin können Sie ohne Konto versenden", // nota 434 V28
      'gia_cliente_domanda': "Sind Sie bereits Kunde?", // nota 478 V3
      'gia_cliente_testo': "Wir finden keinen Kunden mit der E-Mail dieses Kontos. Wenn Sie bereits Kunde sind, verknüpfen Sie Ihr Konto mit E-Mail und Passwort; wenn Sie neu sind, bereiten wir Ihre Zugangsanfrage vor.", // nota 478 V3
      'gia_cliente_testo_apple': "Sie haben Ihre E-Mail vor Apple verborgen, daher können wir Sie nicht erkennen. Wenn Sie bereits Kunde sind, verknüpfen Sie Ihr Konto mit E-Mail und Passwort; wenn Sie neu sind, bereiten wir Ihre Zugangsanfrage vor.", // nota 478 V3
      'gia_cliente_si': "Ja, verknüpfen", // nota 478 V3
      'gia_cliente_no': "Nein, ich bin neu", // nota 478 V3
      'proposta_collega': "Möchten Sie sich beim nächsten Mal mit einem Tippen anmelden? Verknüpfen Sie Ihr Google- oder Apple-Konto.", // nota 478 V3
      'proposta_collega_google': "Möchten Sie sich beim nächsten Mal mit einem Tippen anmelden? Verknüpfen Sie Ihr Google-Konto.", // nota 478 V3
      'collega_google': "Google verknüpfen", // nota 478 V3
      'collega_apple': "Apple verknüpfen", // nota 478 V3
      'collegamento_fatto': "Erledigt: beim nächsten Mal können Sie sich mit einem Tippen anmelden", // nota 478 V3
      'errore_gia_collegato': "Dieses Konto ist bereits mit einem anderen Kunden verknüpft", // nota 478 V3
      'errore_gia_in_attesa': "Ihre Anfrage wartet bereits auf Freigabe", // nota 478 V3
      'inquadra_codice': "Code scannen", // nota 434 V28
      'inquadra_codice_testo': "Richten Sie die Kamera auf den Doc's & Parcels QR-Code oder den Barcode des Kurieretiketts", // nota 434 V28
      'fotocamera_negata': "Erlauben Sie zum Scannen den Kamerazugriff in den Telefoneinstellungen", // nota 434 V28
      'prenota_nuovo_ritiro': "Neue Abholung buchen", // nota 434 V29
      'i_tuoi_ritiri': "Ihre Abholungen", // nota 434 V29
      'copertura_solo_fuori_ue': "Nur für Sendungen außerhalb der Europäischen Union", // nota 434 V29
      // nota 434 V50 V35: preventivo e nuova spedizione
      'peso_kg_breve': 'Gewicht kg',
      'lung_cm': 'Länge cm',
      'larg_cm': 'Breite cm',
      'alt_cm': 'Höhe cm',
      // nota 643: misura della scatola con la fotocamera
      'misura': "Messen",
      'misura_titolo': "Paket messen",
      'misura_fotocamera': "Erlauben Sie zum Messen den Kamerazugriff in den Telefoneinstellungen oder geben Sie die Maße ein", // nota 658
      'misura_passo1': "Zielen Sie auf eine untere Ecke, wo das Paket aufliegt, und tippen Sie auf +",
      'misura_passo2': "Folgen Sie der unteren Kante bis zur nächsten Ecke und tippen Sie auf +",
      'misura_passo3': "Um die Ecke: Folgen Sie der anderen unteren Kante bis zum Ende und tippen Sie auf +",
      'misura_passo4': "Gehen Sie nun an der Kante nach oben und tippen Sie auf +",
      'misura_vicino': "Zu nah: Halten Sie das Telefon etwas weiter weg",
      'misura_lontano': "Zu weit weg: Gehen Sie näher an das Paket",
      'misura_dall_alto': "Schauen Sie etwas mehr von oben auf das Paket",
      'misura_di_lato': "Für die Höhe das Paket von der Seite ansehen, nicht von oben",
      'misura_spigolo': "Zielen Sie auf die Kante, die von der letzten Ecke nach oben geht",
      'misura_squadra': "Folgen Sie der Kante im rechten Winkel zur letzten",
      'misura_spostati': "Bewegen Sie das Fadenkreuz bis zur nächsten Ecke",
      'misura_non_riesco': "Hier klappt das Messen nicht: Versuchen Sie es mit mehr Licht oder geben Sie die Maße von Hand ein",
      'misura_non_supportata': "Dieses Telefon kann nicht mit der Kamera messen: Geben Sie die Maße von Hand ein",
      'misura_segna': "Ecke markieren",
      'misura_indietro': "Letzte Ecke entfernen",
      'misura_scrivi': "Maße eingeben",
      'misura_torna': "Kamera",
      'misura_muovi': "Bewegen Sie das Telefon langsam um das Paket",
      'misura_trovate': "Gefundene Maße",
      'misura_lunghezza': "Länge",
      'misura_larghezza': "Breite",
      'misura_altezza': "Höhe",
      'misura_usa': "Diese Maße verwenden",
      'misura_rifai': "Wiederholen",
      'misura_correggi': "Prüfen Sie die Maße: 1 bis 400 cm",
      'misura_installa': "Installieren Sie den Dienst für Augmented Reality und kommen Sie hierher zurück",
      'misura_non_riuscita': "Messen auf diesem Telefon nicht möglich. Geben Sie die Maße von Hand ein",
      'tariffa': 'Tarif',
      'spedizione_senza_ritiro': 'Sendung ohne Abholung erstellt',
      'spedizione_numero': 'Sendung {n}',
      'peso_e_misure': "Gewicht und Maße", // nota 434 V29
      'dogana_titolo': "Zoll", // nota 434 V29
      'dogana_spiegazione': "Außerhalb der Europäischen Union müssen Waren angemeldet werden: Mit diesen Daten erstellen wir die Proforma-Rechnung für den Zoll.", // nota 434 V29
      'dogana_motivo': "Grund der Ausfuhr", // nota 434 V29
      'dogana_articolo': "Artikel", // nota 434 V29
      'dogana_togli_articolo': "Artikel entfernen", // nota 434 V29
      'dogana_descrizione': "Artikelbeschreibung", // nota 434 V29
      'dogana_quantita': "Menge", // nota 434 V29
      'dogana_valore_unitario': "Stückwert €", // nota 434 V29
      'dogana_hs': "HS-Code", // nota 434 V29
      'dogana_origine': "Ursprungsland", // nota 434 V29
      'dogana_aggiungi_articolo': "Artikel hinzufügen", // nota 434 V29
      'dogana_totale': "Gesamtwert", // nota 434 V29
      'registrazione_testo': "Für die Registrierung genügt Ihre E-Mail: Die übrigen Daten sind freiwillig. Wir prüfen die Anfrage und schreiben Ihnen, sobald das Konto aktiv ist. Bis dahin können Sie mit «Jetzt versenden» versenden.", // nota 434 V50 V56
      'prima_documenti_o_merce': "Wählen Sie zuerst Dokumente oder Ware", // nota 434 V31
      'errore_generico': 'Etwas ist schiefgelaufen, bitte erneut versuchen',
    },
  };
}
