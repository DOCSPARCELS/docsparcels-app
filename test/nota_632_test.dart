import 'package:docsparcels_app/widget/sigla_provincia.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nota 632: provincia per intero -> sigla (stessa tabella del server, capoluoghi_provincia.py)
void main() {
  test('nome per intero diventa la sigla', () {
    expect(siglaProvincia('Roma'), 'RM');
    expect(siglaProvincia('  milano '), 'MI');
    expect(siglaProvincia('Forlì'), 'FC');
    expect(siglaProvincia("L'Aquila"), 'AQ');
    expect(siglaProvincia('Monza e Brianza'), 'MB');
    expect(siglaProvincia('Reggio Emilia'), 'RE');
    expect(siglaProvincia('Pesaro-Urbino'), 'PU');
  });

  test('sigla gia scritta resta, maiuscola', () {
    expect(siglaProvincia('rm'), 'RM');
    expect(siglaProvincia('NA'), 'NA');
  });

  test('non riconosciuta', () {
    expect(siglaProvincia('XX'), isNull);
    expect(siglaProvincia('Romaa'), isNull);
    expect(siglaProvincia(''), isNull);
    // «Reggio» da solo e' ambiguo (RC o RE)
    expect(siglaProvincia('Reggio'), isNull);
  });
}
