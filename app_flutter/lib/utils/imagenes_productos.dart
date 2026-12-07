/// Fotos de los productos incluidas en la app: `assets/productos/<SKU>.<extensión>`.
library;

import 'package:flutter/services.dart';

const String carpetaImagenes = 'assets/productos/';

const List<String> _extensiones = ['png', 'jpg', 'jpeg', 'webp'];

/// Relaciona cada SKU con la ruta de su foto. No distingue mayúsculas en la extensión.
Map<String, String> indexarImagenes(Iterable<String> rutas) {
  final indice = <String, String>{};
  for (final ruta in rutas) {
    if (!ruta.startsWith(carpetaImagenes)) continue;
    final archivo = ruta.substring(carpetaImagenes.length);
    final punto = archivo.lastIndexOf('.');
    if (punto <= 0) continue;
    if (!_extensiones.contains(archivo.substring(punto + 1).toLowerCase())) continue;
    indice[archivo.substring(0, punto).toUpperCase()] = ruta;
  }
  return indice;
}

final Expando<Future<Map<String, String>>> _indices = Expando();

/// Índice de las fotos de [paquete]; se lee una sola vez.
Future<Map<String, String>> imagenesProductos(AssetBundle paquete) {
  return _indices[paquete] ??= AssetManifest.loadFromAssetBundle(paquete)
      .then((manifiesto) => indexarImagenes(manifiesto.listAssets()))
      // Sin manifiesto la tienda sigue funcionando con los iconos de categoría.
      .catchError((Object _) => <String, String>{});
}
