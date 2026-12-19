import 'package:flutter/material.dart';

/// Icona del ritiro (nota 373 V20): omino col carrello. Nota 649: l'omino e il carrello prendono il
/// colore dal tema come le altre icone, le scatole sono sempre marroni. Sono le stesse due immagini del
/// gestionale e del sito (icona-ritiro.css). È più fitta di un'icona Material, va usata qualche punto più grande.
class IconaRitiro extends StatelessWidget {
  const IconaRitiro({super.key, required this.size});

  final double size;

  // ImageIcon non ingrandisce l'immagine oltre la sua misura (BoxFit.scaleDown):
  // con BoxFit.contain l'icona cresce davvero quando serve (home scura, 23.11.26)
  Widget _strato(String nome, [Color? colore]) =>
      Image.asset('assets/immagini/$nome.png', width: size, height: size, fit: BoxFit.contain, color: colore);

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(children: [
          _strato('ritiro_omino', IconTheme.of(context).color),
          _strato('ritiro_scatole'),
        ]),
      );
}
