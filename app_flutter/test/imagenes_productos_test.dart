import 'package:flutter_test/flutter_test.dart';
import 'package:proyecto3/utils/imagenes_productos.dart';

void main() {
  test('relaciona cada SKU con su foto e ignora otros archivos', () {
    final indice = indexarImagenes([
      'assets/productos/ELE-001.png',
      'assets/productos/com-002.JPG',
      'assets/productos/.gitkeep',
      'assets/productos/notas.txt',
      'otra/HOG-001.png',
    ]);

    expect(indice, {
      'ELE-001': 'assets/productos/ELE-001.png',
      'COM-002': 'assets/productos/com-002.JPG',
    });
  });
}
