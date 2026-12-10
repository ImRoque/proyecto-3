import 'package:flutter/material.dart';

import '../models/envio.dart';
import '../models/medio_entrega.dart';
import '../models/pedido.dart';
import '../models/tipo_servicio.dart';
import '../services/api_client.dart';
import '../services/aviso_error.dart';
import '../services/carrito.dart';
import '../services/idempotencia.dart';
import '../utils/diseno.dart';
import '../utils/formato.dart';
import '../widgets/encabezado_movil.dart';
import '../widgets/encabezado_web.dart';
import '../widgets/pagina_web.dart';
import 'confirmacion_screen.dart';
import '../tema.dart';

/// Todos los pedidos de la tienda salen con el mismo tipo de servicio y sin seguro.
const String tipoServicioTienda = 'estandar';

/// Recomendación del medio de envío y confirmación del pedido.
///
/// El medio que decide el recomendador es el definitivo: el cliente solo ve las
/// probabilidades y confirma (o no) su pedido.
class RecomendacionScreen extends StatefulWidget {
  const RecomendacionScreen({
    super.key,
    required this.api,
    required this.carrito,
    required this.paquete,
    required this.recomendacion,
    required this.direccion,
    this.generarClave = generarUuidV4,
  });

  final ApiClient api;
  final Carrito carrito;
  final Paquete paquete;
  final Recomendacion recomendacion;
  final String direccion;
  final String Function() generarClave;

  @override
  State<RecomendacionScreen> createState() => _RecomendacionScreenState();
}

class _RecomendacionScreenState extends State<RecomendacionScreen> {
  /// Misma clave en cada reintento de este pedido, para no duplicarlo.
  late final String _idempotencyKey = widget.generarClave();

  Map<String, MedioEntrega>? _medios;
  List<TipoServicio>? _tipos;

  bool _enviando = false;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _cargarTarifas();
  }

  /// Tarifas del catálogo para mostrar el costo del envío antes de confirmar.
  Future<void> _cargarTarifas() async {
    try {
      final resultados = await Future.wait([
        widget.api.listarMedios(),
        widget.api.listarTiposServicio(),
      ]);
      if (!mounted) return;
      setState(() {
        _medios = {for (final m in resultados[0] as List<MedioEntrega>) m.clave: m};
        _tipos = resultados[1] as List<TipoServicio>;
      });
    } on ApiException {
      // Sin tarifas se puede pedir igual; el servidor calcula el costo.
    }
  }

  /// Mismo cálculo que el servidor: (base + por_km × km) × multiplicador.
  double? get _costoEstimado {
    final datos = _medios?[widget.recomendacion.medioFinal];
    final tipo = _tipos?.where((t) => t.clave == tipoServicioTienda).firstOrNull;
    if (datos == null || tipo == null) return null;
    final costo =
        (datos.costoBase + datos.costoPorKm * widget.paquete.distanciaKm) * tipo.multiplicadorCosto;
    return (costo * 100).roundToDouble() / 100;
  }

  Future<void> _confirmar() async {
    if (_enviando) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final pedido = await widget.api.registrarPedidoProductos(
        SolicitudPedidoProductos(
          productos: [for (final a in widget.carrito.articulos()) a.toJson()],
          ubicacion: widget.paquete.destino.clave,
          direccion: widget.direccion,
          urgente: false,
          seguro: false,
          medio: widget.recomendacion.medioFinal,
          tipoServicio: tipoServicioTienda,
          recomendacion: widget.recomendacion.resumen(),
        ),
        idempotencyKey: _idempotencyKey,
      );
      if (!mounted) return;
      widget.carrito.vaciar();
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmacionScreen(api: widget.api, pedido: pedido),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recomendacion;
    final web = esDisenoWeb(context);
    final envio = <Widget>[
      _ResumenPaquete(paquete: widget.paquete),
      const SizedBox(height: 16),
      _MedioRecomendado(recomendacion: r),
      const SizedBox(height: 24),
      const _Titulo(
        icono: Icons.leaderboard,
        texto: 'Ranking del recomendador',
        ayuda: 'Probabilidad de cada medio, calculada con las reglas de negocio incluidas.',
      ),
      const SizedBox(height: 8),
      for (final posicion in r.ranking) _FilaRanking(posicion: posicion),
    ];
    final confirmacion = <Widget>[
      const _Titulo(icono: Icons.receipt_long, texto: 'Confirma tu pedido'),
      const SizedBox(height: 8),
      _resumenPedido(context),
    ];

    // En web: la recomendación a la izquierda y la confirmación siempre a la vista.
    if (web) {
      return Scaffold(
        appBar: const EncabezadoWeb(volver: 'Volver al carrito'),
        body: PaginaWeb(
          titulo: 'Recomendación de envío',
          anchoMaximo: 1100,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(16), children: envio),
              ),
              SizedBox(
                width: 400,
                child: ListView(padding: const EdgeInsets.all(16), children: confirmacion),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: const EncabezadoMovil(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Recomendación de envío', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              ...envio,
              const SizedBox(height: 24),
              ...confirmacion,
            ],
          ),
        ),
      ),
    );
  }

  Widget _resumenPedido(BuildContext context) {
    final costo = _costoEstimado;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Fila('Productos', formatearPrecio(widget.paquete.subtotalProductos)),
                const SizedBox(height: 4),
                _Fila(
                  'Envío (${nombreMedio(widget.recomendacion.medioFinal)})',
                  costo == null ? 'Se calcula al confirmar' : formatearPrecio(costo),
                ),
                const Divider(height: 20),
                _Fila(
                  'Total',
                  costo == null
                      ? formatearPrecio(widget.paquete.subtotalProductos)
                      : formatearPrecio(widget.paquete.subtotalProductos + costo),
                  destacado: true,
                ),
              ],
            ),
          ),
        ),
        if (error != null) ...[const SizedBox(height: 12), _AvisoPedido(error: error)],
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('confirmar_pedido'),
          onPressed: _enviando ? null : _confirmar,
          icon: _enviando
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
          label: Text(_enviando ? 'Registrando…' : 'Confirmar pedido'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo({required this.icono, required this.texto, this.ayuda});

  final IconData icono;
  final String texto;
  final String? ayuda;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icono, color: tema.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(texto, style: tema.textTheme.titleLarge)),
          ],
        ),
        if (ayuda != null) ...[
          const SizedBox(height: 4),
          Text(ayuda!, style: tema.textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _ResumenPaquete extends StatelessWidget {
  const _ResumenPaquete({required this.paquete});

  final Paquete paquete;

  @override
  Widget build(BuildContext context) {
    final d = paquete.dimensiones;
    final destino = paquete.destino;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('Tu paquete'),
              subtitle: Text(
                '${paquete.piezas} ${paquete.piezas == 1 ? 'pieza' : 'piezas'}: '
                '${paquete.productos.map((p) => '${p.cantidad} × ${p.nombre}').join(', ')}',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Dato(Icons.scale, '${formatearNumero(paquete.pesoKg)} kg'),
                  _Dato(
                    Icons.straighten,
                    '${formatearNumero(d.largo)} × ${formatearNumero(d.ancho)} × '
                    '${formatearNumero(d.alto)} cm',
                  ),
                  _Dato(Icons.route, '${formatearNumero(paquete.distanciaKm)} km'),
                ],
              ),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.place_outlined),
              title: Text('${destino.nombre}, ${destino.estado}'),
              subtitle: Text('Sale de: ${paquete.origen}'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.texto);

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icono, size: 18),
      label: Text(texto),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _MedioRecomendado extends StatelessWidget {
  const _MedioRecomendado({required this.recomendacion});

  final Recomendacion recomendacion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colores = tema.colorScheme;
    final r = recomendacion;
    return Card(
      margin: EdgeInsets.zero,
      color: colores.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: colores.primary,
                  child: Icon(iconoMedio(r.medioFinal), color: colores.onPrimary, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Medio recomendado',
                        style: tema.textTheme.labelLarge?.copyWith(
                          color: colores.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        nombreMedio(r.medioFinal),
                        key: const Key('medio_recomendado'),
                        style: tema.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colores.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        'Probabilidad: ${formatearPorcentaje(r.confianzaFinal)}',
                        style: TextStyle(color: colores.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaRanking extends StatelessWidget {
  const _FilaRanking({required this.posicion});

  final PosicionRanking posicion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final p = posicion;
    final sinProbabilidad = p.confianza == 0;
    // El elegido resalta con borde y etiqueta; los medios en 0 % quedan atenuados para que la
    // vista vaya directo a los que sí tienen probabilidad. El color no es la única señal: el
    // elegido también dice «Recomendado».
    final color = p.elegido ? Paleta.salvia : tema.colorScheme.outline;
    final textoColor = sinProbabilidad ? Paleta.textoSuave : Paleta.grafito;
    return Semantics(
      label:
          '${nombreMedio(p.medio)}, ${formatearPorcentaje(p.confianza)}'
          '${p.elegido ? ', recomendado' : ''}',
      excludeSemantics: true,
      child: Card(
        key: Key('ranking_${p.medio}'),
        margin: const EdgeInsets.only(bottom: 8),
        color: sinProbabilidad ? tema.colorScheme.surfaceContainerLow : null,
        shape: p.elegido
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: color, width: 2),
              )
            : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(iconoMedio(p.medio), size: 20, color: textoColor),
                  const SizedBox(width: 8),
                  Flexible(
                    fit: FlexFit.tight,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            nombreMedio(p.medio),
                            overflow: TextOverflow.ellipsis,
                            style: tema.textTheme.titleMedium?.copyWith(color: textoColor),
                          ),
                        ),
                        if (p.elegido) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Paleta.salvia,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Recomendado',
                              style: tema.textTheme.labelSmall?.copyWith(color: Colors.white),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatearPorcentaje(p.confianza),
                    style: tema.textTheme.titleMedium?.copyWith(
                      color: textoColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: p.confianza,
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: sinProbabilidad ? 0.08 : 0.12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.etiqueta, this.valor, {this.destacado = false});

  final String etiqueta;
  final String valor;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final estilo = destacado
        ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)
        : null;
    return Row(
      children: [
        Expanded(child: Text(etiqueta, style: estilo)),
        Text(valor, style: estilo ?? const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _AvisoPedido extends StatelessWidget {
  const _AvisoPedido({required this.error});

  final ApiException error;

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final aviso = AvisoError.de(error, funcion: 'El registro de pedidos');
    final mensaje = aviso.reintentable
        ? '${aviso.mensaje}\nSi el pedido sí llegó, reintentar no lo duplica.'
        : aviso.mensaje;
    return Card(
      color: colores.errorContainer,
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(Icons.error_outline, color: colores.onErrorContainer),
        title: Text(aviso.titulo, key: const Key('titulo_error_pedido')),
        subtitle: Text(mensaje),
        textColor: colores.onErrorContainer,
      ),
    );
  }
}
