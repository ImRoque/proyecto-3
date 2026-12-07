/// Decide entre los dos diseños de la app: web (pantalla ancha) y móvil.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Ancho a partir del cual se usa el diseño web.
const double anchoWeb = 900;

/// `true` en el navegador o escritorio con la ventana ancha. La app de teléfono y las
/// ventanas angostas usan el diseño móvil.
bool esDisenoWeb(BuildContext context) {
  final escritorio = switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.fuchsia => false,
    _ => true,
  };
  return (kIsWeb || escritorio) && MediaQuery.sizeOf(context).width >= anchoWeb;
}
