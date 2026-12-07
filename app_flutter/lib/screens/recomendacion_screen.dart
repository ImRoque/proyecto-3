import 'package:flutter/material.dart';

import '../models/envio.dart';
import '../models/medio_entrega.dart';
import '../models/pedido.dart';
import '../models/tipo_servicio.dart';
import '../services/api_client.dart';
import '../services/aviso_error.dart';
import '../services/carrito.dart';
import '../services/idempotencia.dart';
import '../utils/formato.dart';
import 'confirmacion_screen.dart';
import '../tema.dart';

/// Recargo del seguro (docs/api.md, "Cálculo del costo").
const double recargoSeguro = 0.10;

/// Recomendación del medio de envío y confirmación del pedido.
///
/// Muestra lo que decidió el recomendador: el ranking del modelo y qué medios descartaron las
/// reglas y por qué. Después el cliente confirma el pedido.
class RecomendacionScreen extends StatefulWidget {
  const RecomendacionScreen({
    super.key,
    required this.api,
    required this.carrito,
    required this.paquete,
    required this.recomendacion,
    required this.direccion,
    required this.urgente,
    this.generarClave = generarUuidV4,
  });

  final ApiClient api;
  final Carrito carrito;
  final Paquete paquete;
  final Recomendacion recomendacion;
  final String direccion;
  final bool urgente;
  final String Function() generarClave;

  @override
  State<RecomendacionScreen> createState() => _RecomendacionScreenState();
}

class _RecomendacionScreenState extends State<RecomendacionScreen> {
  late String _medio = widget.recomendacion.medioFinal;
  late String _tipoServicio = widget.urgente ? 'express' : 'estandar';
  bool _seguro = false;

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

  /// Tarifas del catálogo para mostrar el costo de cada opción antes de confirmar.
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

  /// Mismo cálculo que el servidor: (base + por_km × km) × multiplicador, +10 % con seguro.
  double? _costoEstimado(String medio) {
    final datos = _medios?[medio];
    final tipo = _tipos?.where((t) => t.clave == _tipoServicio).firstOrNull;
    if (datos == null || tipo == null) return null;
    var costo = (datos.costoBase + datos.costoPorKm * widget.paquete.distanciaKm) *
        tipo.multiplicadorCosto;
    if (_seguro) costo += costo * recargoSeguro;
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
          urgente: widget.urgente,
          seguro: _seguro,
          medio: _medio,
          tipoServicio: _tipoServicio,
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
    return Scaffold(
      appBar: AppBar(title: const Text('Recomendación de envío')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ResumenPaquete(paquete: widget.paquete, urgente: widget.urgente),
              const SizedBox(height: 16),
              _MedioRecomendado(recomendacion: r),
              const SizedBox(height: 24),
              const _Titulo(
                icono: Icons.leaderboard,
                texto: 'Ranking del recomendador',
                ayuda: 'Orden de los medios según la probabilidad del modelo y el resultado de '
                    'las reglas de negocio.',
              ),
              const SizedBox(height: 8),
              for (final posicion in r.ranking) _FilaRanking(posicion: posicion),
              const SizedBox(height: 24),
              const _Titulo(icono: Icons.receipt_long, texto: 'Confirma tu pedido'),
              const SizedBox(height: 8),
              _opcionesPedido(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _opcionesPedido(BuildContext context) {
    final tema = Theme.of(context);
    final r = widget.recomendacion;
    final tipos = _tipos;
    final costo = _costoEstimado(_medio);
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Medio de entrega', style: tema.textTheme.titleSmall),
        const SizedBox(height: 4),
        RadioGroup<String>(
          groupValue: _medio,
          onChanged: (valor) {
            if (!_enviando && valor != null) setState(() => _medio = valor);
          },
          child: Column(
            children: [
              for (final medio in r.aptos)
                RadioListTile<String>(
                  key: Key('medio_$medio'),
                  value: medio,
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(iconoMedio(medio)),
                  title: Text(
                    medio == r.medioFinal ? '${nombreMedio(medio)} (recomendado)' : nombreMedio(medio),
                  ),
                  subtitle: _costoEstimado(medio) == null
                      ? null
                      : Text('Envío ${formatearPrecio(_costoEstimado(medio)!)}'),
                ),
            ],
          ),
        ),
        if (r.aptos.length < r.ranking.length)
          Text(
            'Los medios descartados por las reglas no se pueden elegir.',
            style: tema.textTheme.bodySmall,
          ),
        const SizedBox(height: 12),
        if (tipos != null && tipos.isNotEmpty) ...[
          Text('Tipo de servicio', style: tema.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [
              for (final tipo in tipos)
                ButtonSegment(value: tipo.clave, label: Text(tipo.nombre), tooltip: tipo.descripcion),
            ],
            selected: {_tipoServicio},
            onSelectionChanged: _enviando
                ? null
                : (seleccion) => setState(() => _tipoServicio = seleccion.first),
          ),
          const SizedBox(height: 4),
          Text(
            tipos.where((t) => t.clave == _tipoServicio).firstOrNull?.descripcion ?? '',
            style: tema.textTheme.bodySmall,
          ),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Agregar seguro'),
          subtitle: const Text('10 % del costo del envío'),
          value: _seguro,
          onChanged: _enviando ? null : (v) => setState(() => _seguro = v),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Fila('Productos', formatearPrecio(widget.paquete.subtotalProductos)),
                const SizedBox(height: 4),
                _Fila('Envío (${nombreMedio(_medio)})', costo == null ? 'Se calcula al confirmar' : formatearPrecio(costo)),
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
        if (error != null) ...[
          const SizedBox(height: 12),
          _AvisoPedido(error: error),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('confirmar_pedido'),
          onPressed: _enviando ? null : _confirmar,
          icon: _enviando
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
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
  const _ResumenPaquete({required this.paquete, required this.urgente});

  final Paquete paquete;
  final bool urgente;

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
                  _Dato(urgente ? Icons.bolt : Icons.schedule, urgente ? 'Urgente' : 'Sin prisa'),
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
    final descartado = r.ranking.firstWhere((p) => p.medio == r.medioModelo).descartadoPor;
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
                        style: tema.textTheme.labelLarge?.copyWith(color: colores.onPrimaryContainer),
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
                        'Confianza del modelo: ${formatearPorcentaje(r.confianzaFinal)}',
                        style: TextStyle(color: colores.onPrimaryContainer),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (r.corregidoPorReglas && descartado != null)
              _Etiqueta(
                key: const Key('aviso_corregido'),
                icono: Icons.gavel,
                color: Paleta.arena,
                texto:
                    'Corregido por reglas: el modelo propuso ${nombreMedio(r.medioModelo)} '
                    '(${formatearPorcentaje(r.confianza)}), pero se descartó por '
                    '${descartado.codigo} · ${descartado.nombre}: ${descartado.detalle}.',
              )
            else
              _Etiqueta(
                icono: Icons.verified,
                color: Paleta.salvia,
                texto:
                    'Sin corrección: es la primera opción del modelo y cumple todas las reglas.',
              ),
          ],
        ),
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta({super.key, required this.icono, required this.color, required this.texto});

  final IconData icono;
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(texto)),
        ],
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
    final descartado = p.descartadoPor;
    final Color color;
    final String estado;
    if (p.elegido) {
      color = Paleta.salvia;
      estado = 'Elegido';
    } else if (p.apto) {
      color = tema.colorScheme.primary;
      estado = 'Apto';
    } else {
      color = tema.colorScheme.error;
      estado = 'Descartado · ${descartado!.codigo}';
    }
    return Card(
      key: Key('ranking_${p.medio}'),
      margin: const EdgeInsets.only(bottom: 8),
      shape: p.elegido
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: color, width: 2),
            )
          : null,
      child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text('${p.posicion}', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ),
          title: Row(
            children: [
              Icon(iconoMedio(p.medio), size: 20),
              const SizedBox(width: 6),
              Expanded(child: Text(nombreMedio(p.medio), style: tema.textTheme.titleMedium)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  estado,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: p.confianza,
                        minHeight: 8,
                        color: color,
                        backgroundColor: color.withValues(alpha: 0.12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 56,
                    child: Text(formatearPorcentaje(p.confianza), textAlign: TextAlign.end),
                  ),
                ],
              ),
              if (descartado != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${descartado.nombre}: ${descartado.detalle}',
                  style: TextStyle(color: tema.colorScheme.error),
                ),
              ],
            ],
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
