import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../schermate/entrata.dart';
import '../schermate/le_mie_spedizioni.dart';
import '../schermate/nuova_spedizione.dart' show SchermataNuovaSpedizione;
import '../schermate/preventivo.dart' show SchermataPreventivo;
import 'preventivi_staff.dart';
import '../schermate/pagamenti_fatture.dart' show SchermataPagamentiFatture;
import '../schermate/mio_profilo.dart' show SchermataRubrica;
import '../schermate/profilo.dart';
import '../servizi/api.dart';
import '../servizi/notifiche.dart';
import '../stile.dart';
import '../widget/icona_ritiro.dart';
import '../widget/scelta_tema.dart';
import 'assistente.dart';
import 'blocco_staff.dart';
import 'per_cliente.dart';
import 'ritiri_staff.dart';
import 'testi_admin.dart';

/// Nota 510 V3, rifatta con la nota 510 V9: la home di admin e operatori e' la home dei clienti
/// ([SchermataProfilo] con staff: true), con gli stessi componenti. Qui restano solo le cose dello staff.
class SchermataHomeStaff extends StatelessWidget {
  const SchermataHomeStaff({super.key});

  @override
  Widget build(BuildContext context) => const SchermataProfilo(staff: true);
}

/// Dati della home dello staff: permessi (con le card) e ultime spedizioni.
typedef DatiHomeStaff = ({
  Map<String, dynamic> permessi,
  List<Map<String, dynamic>> ultime,
});

class HomeStaff {
  /// Entrando: le chiamate vanno agli indirizzi dello staff e il blocco con Face ID / impronta e' attivo.
  static void avvia() {
    Api.staff = true;
    BloccoStaff.attiva();
  }

  /// Nota 510 V10: interruttore «Genera spedizioni» dell'utente (il server rifiuta comunque)
  static bool puoGenerare = true;

  /// Nota 510 V29: la nuova spedizione fatta dall'app si genera subito (admin; operatore con
  /// «Genera» acceso e il permesso del gestionale). Lo decide il server; senza, resta richiesta
  static bool generaSubito = false;

  /// Nota 510 V30: con «Genera» spento l'operatore consulta soltanto: niente Nuova spedizione e
  /// niente «Spedisci» dal preventivo o dalla scheda del contatto (il server rifiuta comunque)
  static bool puoSpedire = true;

  /// Nota 641: icona dell'Assistente (interruttore «AI» dell'utente)
  static bool assistente = false;

  /// Nota 617 V3: Modifica e Salva del form contatto del gestionale
  static bool modificaContatti = false;

  static Future<DatiHomeStaff> carica() async {
    final permessi = await Api.adminPermessi();
    final card = ((permessi['card'] as Map?) ?? {}).cast<String, dynamic>();
    Notifiche.campanellaAdmin = permessi['ruolo'] == 'admin'; // nota 638
    // Nota 510 V10: «Genera spedizioni» spento nella sezione Utenti = niente Conferma
    puoGenerare = (permessi['interruttori'] as Map?)?['genera_spedizioni'] != false;
    generaSubito = permessi['genera_subito'] == true;
    puoSpedire = permessi['puo_spedire'] != false;
    modificaContatti = permessi['modifica_contatti'] == true;
    assistente = permessi['assistente'] == true;
    // le letture facoltative non fermano la home (solo la chiave non valida riporta all'entrata)
    Future<Map<String, dynamic>?> facoltativa(Future<Map<String, dynamic>> chiamata) async {
      try {
        return await chiamata;
      } on ErroreApi catch (e) {
        if (e.codice == 'chiave_non_valida') rethrow;
        return null;
      }
    }

    // Nota 645: la card «Incomplete» col suo conteggio non c'e' piu', e' uno dei pulsanti
    final elenco = card['spedizioni'] == true ? await facoltativa(Api.leMieSpedizioni()) : null;
    final ultime = ((elenco?['spedizioni'] as List?) ?? []).cast<Map<String, dynamic>>().take(5).toList();
    return (permessi: permessi, ultime: ultime);
  }

  /// I pulsanti verdi della home, come quelli dei clienti, secondo i permessi del gestionale.
  /// Nota 623: due righe da due, Nuova spedizione | Calcola preventivo e Spedizioni | Preventivi;
  /// Contatti resta solo nel menu in basso.
  /// Nota 645: terza riga, Incomplete | Ritiri (al posto della card larga «Incomplete»)
  static List<(Widget, String, Widget)> voci(Map<String, dynamic> card) => [
        if (card['nuova_spedizione'] == true)
          (const Icon(Symbols.package_2) as Widget, TestiAdmin.t('nuova_spedizione'), nuovaSpedizione()),
        if (card['preventivo'] == true) (const Icon(Symbols.calculate), TestiAdmin.t('calcola_preventivo'), preventivo()),
        if (card['spedizioni'] == true)
          (const Icon(Symbols.list_alt), TestiAdmin.t('spedizioni'),
              const SchermataLeMieSpedizioni(modo: ModoElenco.spedizioni) as Widget),
        if (card['preventivo'] == true)
          (const Icon(Symbols.request_quote), TestiAdmin.t('preventivi'), const SchermataPreventiviStaff() as Widget),
        if (card['da_confermare'] == true)
          (const Icon(Symbols.pending_actions), TestiAdmin.t('da_confermare'),
              const SchermataLeMieSpedizioni(modo: ModoElenco.daConfermare) as Widget),
        if (card['ritiri'] == true)
          (const IconaRitiro(size: 20), TestiAdmin.t('ritiri'), const SchermataRitiriStaff() as Widget),
      ];

  // Le sezioni dei passi successivi della nota 510 V8: finche' non ci sono, «In arrivo»
  /// [cliente]: contatto gia' scelto come Societa' (pulsanti della scheda del contatto)
  static Widget nuovaSpedizione({Map<String, dynamic>? cliente}) => SchermataSceltaCliente(
      titolo: TestiAdmin.t('nuova_spedizione'),
      cliente: cliente,
      occasionale: true, // nota 510 V14
      poi: () => const SchermataNuovaSpedizione());
  static Widget preventivo({Map<String, dynamic>? cliente}) => SchermataSceltaCliente(
      titolo: TestiAdmin.t('preventivo'),
      cliente: cliente,
      occasionale: true, // nota 510 V12
      poi: () => const SchermataPreventivo());

  /// Nota 617 V3: dalla scheda del contatto. «Spedisci» = spedisci a questo contatto (e' il
  /// destinatario), «Ricevi» = ricevi da questo contatto (e' il mittente). Il cliente per cui si
  /// lavora (Societa') resta il contatto, come prima.
  static Widget spedisciA(Map<String, dynamic> c) => SchermataSceltaCliente(
      titolo: TestiAdmin.t('nuova_spedizione'),
      cliente: c,
      verso: 'a', // nota 623
      occasionale: true,
      poi: () => SchermataNuovaSpedizione(daPreventivo: {
            'dest': {'contatto': c},
            'mitt_vuoto': true,
          }));
  static Widget riceviDa(Map<String, dynamic> c) => SchermataSceltaCliente(
      titolo: TestiAdmin.t('nuova_spedizione'),
      cliente: c,
      verso: 'da', // nota 623
      occasionale: true,
      poi: () => SchermataNuovaSpedizione(daPreventivo: {
            'mitt': {'contatto': c}
          }));
  static Widget preventivoA(Map<String, dynamic> c) => SchermataSceltaCliente(
      titolo: TestiAdmin.t('preventivo'), cliente: c, verso: 'a', occasionale: true, poi: () => SchermataPreventivo(arrivo: c));
  static Widget preventivoDa(Map<String, dynamic> c) => SchermataSceltaCliente(
      titolo: TestiAdmin.t('preventivo'), cliente: c, verso: 'da', occasionale: true, poi: () => SchermataPreventivo(partenza: c));
  static Widget contatti() => const SchermataRubrica(codiceCliente: '', staff: true);
  static Widget fatture() => const SchermataPagamentiFatture(conCredito: false);
}

/// Le tre lineette della home dello staff: tema chiaro o scuro ed Esci.
Future<void> menuStaff(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SceltaTema(iconeColorate: true),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Symbols.logout),
              title: Text(TestiAdmin.t('esci')),
              onTap: () {
                Navigator.pop(c);
                esciStaff(context);
              },
            ),
          ]),
        ),
      ),
    );

/// Uscita dello staff: chiede conferma, spegne il blocco e torna all'entrata.
Future<void> esciStaff(BuildContext context, {bool conferma = true}) async {
  if (conferma) {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        shape: const RoundedRectangleBorder(borderRadius: Stile.angoli),
        content: Text(TestiAdmin.t('esci_domanda'), textAlign: TextAlign.center),
        // Nota 510 V6: i due pulsanti in una riga, ognuno con la sua meta' (come nell'entrata):
        // da solo il pulsante verde del tema vorrebbe una larghezza infinita
        actions: [
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.pop(c, false),
                child: Text(TestiAdmin.t('annulla')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(TestiAdmin.t('esci')))),
          ]),
        ],
      ),
    );
    if (si != true) return;
  }
  BloccoStaff.disattiva();
  ConversazioneAssistente.azzera();
  await Api.esci();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SchermataEntrata()), (_) => false);
}
