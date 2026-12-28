import 'package:flutter/material.dart';

import '../servizi/api.dart';
import '../stile.dart';
import '../testi.dart';
import '../widget/un_tocco.dart';
import '../widget/avviso_cellulare.dart';
import '../widget/barra.dart';
import '../widget/sigla_provincia.dart';
import 'testi_admin.dart';

/// Nota 623: un'incompleta si corregge una sezione alla volta (Mittente, Destinatario, Colli),
/// toccandola nella scheda; «Torna al riepilogo» salva e riporta subito alla scheda, da dove si
/// apre Servizi e si fa Salva o Genera. [campo] (es. 'dest_provincia') e' il campo da correggere
/// indicato dall'errore della generazione: si vede in rosso, col cursore dentro.
/// Ritorna (Navigator.pop) {'ricalcola': bool} se ha salvato qualcosa.
class SchermataModificaIncompleta extends StatefulWidget {
  const SchermataModificaIncompleta(
      {super.key, required this.spedizioneId, required this.sezione, this.campo, this.messaggio, this.richiesta = false});

  final int spedizioneId;

  /// Nota 632: [spedizioneId] e' una richiesta dal sito ancora da confermare (stessi campi)
  final bool richiesta;

  /// 'mitt', 'dest' o 'colli'
  final String sezione;
  final String? campo;

  /// Il motivo per cui si e' arrivati qui (errore della generazione), scritto in alto
  final String? messaggio;

  @override
  State<SchermataModificaIncompleta> createState() => _SchermataModificaIncompletaState();
}

const _campiLato = ['societa', 'contatto', 'indirizzo', 'indirizzo2', 'cap', 'citta', 'provincia', 'telefono', 'email'];
const _misure = ['peso', 'lunghezza', 'larghezza', 'altezza'];

class _SchermataModificaIncompletaState extends State<SchermataModificaIncompleta> with UnTocco<SchermataModificaIncompleta> {
  Map<String, dynamic>? _dati;
  final Map<String, TextEditingController> _campi = {};
  final Map<String, FocusNode> _fuochi = {};
  final List<Map<String, TextEditingController>> _colli = [];
  String? _errore;
  String? _campoErrato;
  bool _attesa = true;
  bool _invio = false;
  final Set<String> _avvertiti = {};

  bool get _lato => widget.sezione != 'colli';

  @override
  void initState() {
    super.initState();
    _campoErrato = widget.campo;
    _errore = widget.messaggio;
    _carica();
  }

  @override
  void dispose() {
    for (final c in _campi.values) {
      c.dispose();
    }
    for (final f in _fuochi.values) {
      f.dispose();
    }
    for (final collo in _colli) {
      for (final c in collo.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  static String _numero(dynamic v) {
    final n = v is num ? v : num.tryParse('${v ?? ''}');
    if (n == null || n == 0) return '';
    return n == n.roundToDouble() ? '${n.toInt()}' : n.toString().replaceAll('.', ',');
  }

  Future<void> _carica() async {
    try {
      final d = await Api.datiIncompletaStaff(widget.spedizioneId, richiesta: widget.richiesta);
      if (!mounted) return;
      setState(() {
        _dati = d;
        if (_lato) {
          final lato = ((d[widget.sezione] as Map?) ?? {}).cast<String, dynamic>();
          for (final c in _campiLato) {
            _campi[c] = TextEditingController(text: '${lato[c] ?? ''}');
            _fuochi[c] = FocusNode();
          }
          // Nota 632: la provincia si controlla appena si esce dal campo, non solo salvando
          _fuochi['provincia']!.addListener(() {
            if (mounted && !_fuochi['provincia']!.hasFocus) _provinciaOk(cursore: false);
          });
        } else {
          for (final c in ((d['colli'] as List?) ?? []).cast<Map>()) {
            _colli.add({
              'id': TextEditingController(text: '${c['id']}'),
              for (final m in _misure) m: TextEditingController(text: _numero(c[m])),
            });
          }
        }
      });
      // il campo indicato dall'errore: cursore dentro
      final campo = _campoErrato?.replaceFirst('${widget.sezione}_', '');
      if (campo != null && _fuochi[campo] != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _fuochi[campo]!.requestFocus();
        });
      }
    } on ErroreApi catch (e) {
      if (mounted) setState(() => _errore = e.messaggio ?? TestiAdmin.t('errore_caricamento'));
    } finally {
      if (mounted) setState(() => _attesa = false);
    }
  }

  /// Stessa regola del cellulare della nuova spedizione (nota 623: mittente e destinatario)
  Future<bool> _cellulareOk() async {
    if (!_lato) return true;
    final t = Testi.di(context);
    final nazione = '${((_dati?[widget.sezione] as Map?) ?? {})['codice_nazione'] ?? 'IT'}';
    final voci = cellulareSezione(_campi['telefono']!.text, nazione, t, sezione: widget.sezione);
    final bloccanti = cellulariBloccanti(voci);
    if (bloccanti.isNotEmpty) {
      await mostraAvvisoCellulari(context, bloccanti, titolo: t.t('attenzione'), ok: t.t('ok'));
      if (!mounted) return false;
      setState(() {
        _campoErrato = '${widget.sezione}_telefono';
        _errore = '${bloccanti.first['bordo']}';
      });
      _fuochi['telefono']?.requestFocus();
      return false;
    }
    final avvertenze = avvertenzeNuove(voci, _avvertiti);
    if (avvertenze.isNotEmpty) {
      final si = await confermaNoveCifre(context, avvertenze, titolo: t.t('attenzione'));
      if (!mounted || !si) {
        _fuochi['telefono']?.requestFocus();
        return false;
      }
      segnaAvvertiti(avvertenze, _avvertiti);
    }
    return true;
  }

  /// Nota 632: provincia italiana scritta per intero e riconosciuta -> subito la sigla di 2 lettere;
  /// non riconosciuta -> avviso in rosso e non si va avanti. All'estero resta com'e'.
  bool _provinciaOk({bool cursore = true}) {
    if (!_lato) return true;
    final campo = _campi['provincia'];
    final nazione = '${((_dati?[widget.sezione] as Map?) ?? {})['codice_nazione'] ?? 'IT'}'.toUpperCase();
    if (campo == null || nazione != 'IT' || campo.text.trim().isEmpty) return true;
    final sigla = siglaProvincia(campo.text);
    if (sigla != null) {
      if (campo.text != sigla) campo.text = sigla;
      if (_campoErrato == '${widget.sezione}_provincia') {
        setState(() {
          _campoErrato = null;
          _errore = null;
        });
      }
      return true;
    }
    setState(() {
      _campoErrato = '${widget.sezione}_provincia';
      _errore = TestiAdmin.t('provincia_non_riconosciuta')
          .replaceAll('{lato}', TestiAdmin.t('lato_${widget.sezione}'))
          .replaceAll('{p}', campo.text.trim());
    });
    if (cursore) _fuochi['provincia']?.requestFocus();
    return false;
  }

  Future<void> _salvaETorna() async {
    FocusScope.of(context).unfocus();
    if (!_provinciaOk()) return;
    if (!await _cellulareOk()) return;
    setState(() {
      _invio = true;
      _errore = null;
      _campoErrato = null;
    });
    try {
      final r = await Api.salvaDatiIncompletaStaff(widget.spedizioneId, richiesta: widget.richiesta, {
        if (_lato) widget.sezione: {for (final e in _campi.entries) e.key: e.value.text.trim()},
        if (!_lato)
          'colli': [
            for (final c in _colli)
              {
                'id': int.tryParse(c['id']!.text),
                for (final m in _misure) m: c[m]!.text.trim().replaceAll(',', '.'),
              }
          ],
      });
      if (!mounted) return;
      Navigator.pop(context, {'ricalcola': r['ricalcola'] == true});
    } on ErroreApi catch (e) {
      if (!mounted) return;
      setState(() {
        _errore = e.messaggio ?? TestiAdmin.t('errore_caricamento');
        _campoErrato = e.corpo?['campo'] as String?;
      });
      final campo = _campoErrato?.replaceFirst('${widget.sezione}_', '');
      if (campo != null) _fuochi[campo]?.requestFocus();
    } finally {
      if (mounted) setState(() => _invio = false);
    }
  }

  InputDecoration _decorazione(String etichetta, String campo) {
    final errato = _campoErrato == campo || (_campoErrato == 'colli' && campo.startsWith('colli'));
    return InputDecoration(
      labelText: etichetta,
      isDense: true,
      enabledBorder: errato ? const OutlineInputBorder(borderSide: BorderSide(color: Stile.rosso, width: 1.5)) : null,
      focusedBorder: errato ? const OutlineInputBorder(borderSide: BorderSide(color: Stile.rosso, width: 2)) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Testi.di(context);
    final titolo = switch (widget.sezione) {
      'mitt' => TestiAdmin.t('mittente'),
      'dest' => TestiAdmin.t('destinatario'),
      _ => TestiAdmin.t('colli'),
    };
    return Scaffold(
      appBar: barraApp(context, titolo: titolo),
      bottomNavigationBar: _dati == null
          ? null
          : SafeArea(
              child: Padding(
                // Nota 638: con la tastiera aperta il pulsante sale sopra (prima restava coperto)
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Stile.verdePulsanti,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _invio || occupato ? null : () => unTocco(_salvaETorna),
                  icon: _invio || occupato
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.fact_check_outlined),
                  label: Text(TestiAdmin.t('torna_al_riepilogo'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
      body: SafeArea(
        child: _attesa
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (_errore != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Stile.rosso.withValues(alpha: 0.08),
                        border: Border.all(color: Stile.rosso),
                        borderRadius: Stile.angoli,
                      ),
                      child: Text(_errore!, style: const TextStyle(color: Stile.rosso, fontWeight: FontWeight.w600)),
                    ),
                  if (_dati != null && _lato) ..._campiSezione(t),
                  if (_dati != null && !_lato) ..._campiColli(),
                ],
              ),
      ),
    );
  }

  List<Widget> _campiSezione(Testi t) {
    final lato = ((_dati![widget.sezione] as Map?) ?? {}).cast<String, dynamic>();
    Widget campo(String c, {TextInputType? tipo, int? righe}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _campi[c],
            focusNode: _fuochi[c],
            // Nota 638: col testo su piu' righe la tastiera aveva «a capo» e non si chiudeva
            keyboardType: tipo ?? TextInputType.text,
            textInputAction: TextInputAction.done,
            // nota 623 (punto 4): un indirizzo lungo va a capo e si legge intero
            minLines: 1,
            maxLines: righe ?? 1,
            textCapitalization: c == 'provincia' ? TextCapitalization.characters : TextCapitalization.none,
            decoration: _decorazione(TestiAdmin.t('campo_$c'), '${widget.sezione}_$c'),
          ),
        );
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InputDecorator(
          decoration: InputDecoration(labelText: TestiAdmin.t('campo_nazione'), isDense: true),
          child: Text('${lato['nazione'] ?? lato['codice_nazione'] ?? ''}'),
        ),
      ),
      campo('societa', righe: 3),
      campo('contatto', righe: 2),
      campo('indirizzo', righe: 4),
      campo('indirizzo2', righe: 3),
      Row(children: [
        Expanded(flex: 2, child: campo('cap')),
        const SizedBox(width: 10),
        Expanded(flex: 3, child: campo('citta', righe: 2)),
        const SizedBox(width: 10),
        Expanded(flex: 2, child: campo('provincia')),
      ]),
      campo('telefono', tipo: TextInputType.phone),
      campo('email', tipo: TextInputType.emailAddress),
    ];
  }

  List<Widget> _campiColli() => [
        for (final (i, c) in _colli.indexed) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 4),
            child: Text(TestiAdmin.t('collo_n').replaceAll('{n}', '${i + 1}'),
                style: TextStyle(color: Stile.verdeTesto, fontWeight: FontWeight.w700)),
          ),
          Row(children: [
            for (final (j, m) in _misure.indexed) ...[
              if (j > 0) const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: c[m],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: _decorazione(
                      TestiAdmin.t(m == 'peso' ? 'peso_kg' : '${m}_cm'), 'colli_$i'),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 12),
        ],
      ];
}
