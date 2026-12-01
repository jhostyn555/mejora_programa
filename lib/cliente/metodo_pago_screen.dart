import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:trufi_core_maps/trufi_core_maps.dart';
import 'package:trufi_core_ui/trufi_core_ui.dart';
import 'package:trufi_core_utils/trufi_core_utils.dart';

import 'cliente_registro_service.dart';
import 'pago_datos.dart';
import 'ruta_pago_datos.dart';
import 'ruta_pago_resumen.dart';
import 'selector_linea.dart';
import 'tarifa_pago_datos.dart';
import '../live_map/mapa_en_vivo_global.dart';

const _centroPorDefecto = LatLng(-17.3988354, -66.1626903);
const _estiloMapa = 'https://maps.trufi.app/styles/osm-liberty/style.json';
const _colorRutaCliente = Color(0xFF1565C0);

typedef ConstructorMapaPago =
    Widget Function(
      LatLng centro,
      List<WidgetMarker> marcadores,
      List<TrufiLayer> capas,
    );

abstract class UbicacionPago {
  LocationResult? get currentLocation;

  Future<LocationPermissionStatus> checkPermission();

  Future<LocationPermissionStatus> requestPermission();

  Future<bool> startTracking();

  void addListener(VoidCallback listener);

  void removeListener(VoidCallback listener);

  void dispose();
}

class _UbicacionPagoImpl implements UbicacionPago {
  _UbicacionPagoImpl(this._ubicacion);

  final LocationService _ubicacion;

  @override
  LocationResult? get currentLocation => _ubicacion.currentLocation;

  @override
  Future<LocationPermissionStatus> checkPermission() =>
      _ubicacion.checkPermission();

  @override
  Future<LocationPermissionStatus> requestPermission() =>
      _ubicacion.requestPermission();

  @override
  Future<bool> startTracking() => _ubicacion.startTracking();

  @override
  void addListener(VoidCallback listener) => _ubicacion.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _ubicacion.removeListener(listener);

  @override
  void dispose() => _ubicacion.dispose();
}

/// Entrada del menú lateral para el flujo de pagos del cliente.
class MetodoPagoTrufiScreen extends TrufiScreen {
  MetodoPagoTrufiScreen({required this.mapaEnVivo});

  final MapaEnVivoGlobal mapaEnVivo;

  @override
  String get id => 'metodo_pago';

  @override
  String get path => '/metodo-pago';

  @override
  Widget Function(BuildContext context) get builder =>
      (_) => MetodoPagoScreen(mapaEnVivo: mapaEnVivo);

  @override
  ScreenMenuItem? get menuItem =>
      const ScreenMenuItem(icon: Icons.payment_rounded, order: 6);

  @override
  List<LocalizationsDelegate> get localizationsDelegates => const [];

  @override
  bool get hasOwnAppBar => true;

  @override
  String getLocalizedTitle(BuildContext context) => 'Método de pago';
}

/// Flujo del cliente: elegir línea -> ver la ruta trazada -> consultar los
/// vehículos en vivo -> tocar un vehículo -> registrar el pago por QR o tarjeta.
class MetodoPagoScreen extends StatefulWidget {
  const MetodoPagoScreen({
    super.key,
    required this.mapaEnVivo,
    this.servicio,
    this.ubicacion,
    this.constructorMapa,
  });

  final MapaEnVivoPago mapaEnVivo;
  final ClientePagoDataSource? servicio;
  final UbicacionPago? ubicacion;
  final ConstructorMapaPago? constructorMapa;

  @override
  State<MetodoPagoScreen> createState() => _MetodoPagoScreenState();
}

class _MetodoPagoScreenState extends State<MetodoPagoScreen> {
  late final ClientePagoDataSource _servicio;
  late final UbicacionPago _ubicacion;
  late final bool _ubicacionPropia;
  late Future<List<Map<String, dynamic>>> _lineas;
  late Future<RutaPagoDetalle?> _ruta;

  Map<String, dynamic>? _lineaSeleccionada;
  int? _idLinea;
  LatLng? _miUbicacion;
  bool _ubicacionActiva = false;
  bool _modoVehiculos = false;
  bool _esVuelta = false;

  @override
  void initState() {
    super.initState();
    _servicio = widget.servicio ?? ClienteRegistroService();
    _lineas = _servicio.lineasDisponibles();
    _ruta = Future<RutaPagoDetalle?>.value(null);
    if (widget.ubicacion == null) {
      _ubicacion = _UbicacionPagoImpl(LocationService());
      _ubicacionPropia = true;
    } else {
      _ubicacion = widget.ubicacion!;
      _ubicacionPropia = false;
    }
    _iniciarUbicacion();
  }

  @override
  void dispose() {
    _ubicacion.removeListener(_alCambiarUbicacion);
    if (_ubicacionPropia) _ubicacion.dispose();
    unawaited(widget.mapaEnVivo.establecerIdLinea(null));
    super.dispose();
  }

  Future<void> _iniciarUbicacion() async {
    var estado = await _ubicacion.checkPermission();
    if (estado != LocationPermissionStatus.granted) {
      estado = await _ubicacion.requestPermission();
    }
    if (estado != LocationPermissionStatus.granted) return;
    final iniciado = await _ubicacion.startTracking();
    if (!iniciado || !mounted) return;
    _ubicacion.addListener(_alCambiarUbicacion);
    _alCambiarUbicacion();
    if (mounted) setState(() => _ubicacionActiva = true);
  }

  void _alCambiarUbicacion() {
    final ubicacion = _ubicacion.currentLocation;
    if (ubicacion == null) return;
    final nuevo = LatLng(ubicacion.latitude, ubicacion.longitude);
    if (!mounted) return;
    setState(() => _miUbicacion = nuevo);
  }

  void _recargarLineas() => setState(() {
    _lineaSeleccionada = null;
    _lineas = _servicio.lineasDisponibles();
  });

  void _recargarRuta() {
    final idLinea = _idLinea;
    if (idLinea == null) return;
    setState(() => _ruta = _servicio.rutaDeLinea(idLinea, esVuelta: _esVuelta));
  }

  Future<void> _siguiente() async {
    final linea = _lineaSeleccionada;
    if (linea == null) return;
    final valor = linea['id_linea'];
    final idLinea = valor is int ? valor : int.tryParse('$valor');
    if (idLinea == null) return;

    setState(() {
      _idLinea = idLinea;
      _modoVehiculos = false;
      _esVuelta = false;
      _ruta = _servicio.rutaDeLinea(idLinea);
    });
    await widget.mapaEnVivo.establecerIdLinea(idLinea);
  }

  void _volver() {
    unawaited(widget.mapaEnVivo.establecerIdLinea(null));
    setState(() {
      _idLinea = null;
      _lineaSeleccionada = null;
      _modoVehiculos = false;
      _esVuelta = false;
      _ruta = Future<RutaPagoDetalle?>.value(null);
    });
  }

  void _cambiarVuelta(bool esVuelta) {
    final idLinea = _idLinea;
    if (idLinea == null || _esVuelta == esVuelta) return;
    setState(() {
      _esVuelta = esVuelta;
      _ruta = _servicio.rutaDeLinea(idLinea, esVuelta: esVuelta);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_idLinea == null) return _seleccionLinea();
    if (_modoVehiculos) return _mapaEnVivo();
    return _vistaRuta();
  }

  Widget _seleccionLinea() {
    return Scaffold(
      appBar: AppBar(title: const Text('Método de pago')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '¿A qué línea vas a pagar?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Filtra y elige la línea para ver su ruta y vehículos en el mapa.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _lineas,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return Column(
                      children: [
                        Text('No se pudieron cargar las líneas: ${snap.error}'),
                        FilledButton(
                          onPressed: _recargarLineas,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    );
                  }
                  return SelectorLinea(
                    lineas: snap.data ?? const <Map<String, dynamic>>[],
                    seleccionadaId: _idDe(_lineaSeleccionada),
                    onSeleccionar: (linea) =>
                        setState(() => _lineaSeleccionada = linea),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _lineaSeleccionada == null ? null : _siguiente,
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Siguiente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _vistaRuta() {
    final nombre = _lineaSeleccionada?['nombre_linea'] ?? 'Línea';
    return Scaffold(
      appBar: AppBar(
        title: Text('Ruta de $nombre'),
        leading: BackButton(onPressed: _volver),
      ),
      body: FutureBuilder<RutaPagoDetalle?>(
        future: _ruta,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('No se pudo cargar la ruta: ${snap.error}'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _recargarRuta,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            );
          }
          final detalle = snap.data;
          if (detalle == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Esta línea no tiene una ruta registrada.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => setState(() => _modoVehiculos = true),
                      icon: const Icon(Icons.directions_bus),
                      label: const Text('Ver vehículos en vivo'),
                    ),
                  ],
                ),
              ),
            );
          }
          return Column(
            children: [
              Expanded(flex: 3, child: _mapaRuta(detalle)),
              Flexible(
                flex: 2,
                child: SingleChildScrollView(
                  child: RutaPagoResumen(
                    detalle: detalle,
                    esVuelta: _esVuelta,
                    onCambiarVuelta:
                        detalle.tarifa?.permiteElegirDireccion == true
                        ? _cambiarVuelta
                        : null,
                    onVerVehiculos: () => setState(() => _modoVehiculos = true),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _mapaRuta(RutaPagoDetalle detalle) {
    final centro = detalle.puntosTrazado.isEmpty
        ? _miUbicacion ?? _centroPorDefecto
        : detalle.puntosTrazado.first;
    final marcadores = <WidgetMarker>[
      for (final entrada in detalle.puntosParada.asMap().entries)
        WidgetMarker(
          id: 'ruta-pago-parada-${entrada.key}',
          position: entrada.value,
          size: const Size(28, 28),
          child: CircleAvatar(
            backgroundColor: const Color(0xFF4CAF50),
            child: Text('${entrada.key + 1}'),
          ),
        ),
      WidgetMarker(
        id: 'mi-ubicacion-ruta',
        position: _miUbicacion ?? _centroPorDefecto,
        size: const Size(44, 44),
        child: const _MarcadorCliente(),
      ),
    ];
    final lineas = <TrufiLine>[
      if (detalle.puntosTrazado.length >= 2)
        TrufiLine(
          id: 'ruta-pago-cliente-linea',
          position: List<LatLng>.unmodifiable(detalle.puntosTrazado),
          color: _colorRutaCliente,
          lineWidth: 5,
          activeDots: true,
          layerLevel: 2,
        ),
    ];
    final capas = <TrufiLayer>[
      TrufiLayer(
        id: 'ruta-pago-cliente',
        lines: List<TrufiLine>.unmodifiable(lineas),
        markers: const <TrufiMarker>[],
        layerLevel: 3,
      ),
    ];
    return _construirMapa(centro, marcadores, capas);
  }

  Widget _construirMapa(
    LatLng centro,
    List<WidgetMarker> marcadores,
    List<TrufiLayer> capas,
  ) {
    final constructor = widget.constructorMapa;
    if (constructor != null) return constructor(centro, marcadores, capas);
    return TrufiMap(
      styleString: _estiloMapa,
      initialCamera: TrufiCameraPosition(target: centro, zoom: 14),
      layers: List<TrufiLayer>.unmodifiable(capas),
      widgetMarkers: List<WidgetMarker>.unmodifiable(marcadores),
    );
  }

  Widget _mapaEnVivo() {
    final nombre = _lineaSeleccionada?['nombre_linea'] ?? 'Línea';
    return Scaffold(
      appBar: AppBar(
        title: Text('Vehículos de $nombre'),
        leading: BackButton(onPressed: _volver),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: widget.mapaEnVivo.fotograma,
        builder: (context, fotograma, _) {
          final estado = widget.mapaEnVivo.estado;
          final marcadores = <WidgetMarker>[
            for (final vehiculo in estado.vehiculos)
              WidgetMarker(
                id: 'pagar-vehiculo-${vehiculo.idVehiculo}',
                position: vehiculo.posicion,
                size: const Size(44, 44),
                child: GestureDetector(
                  key: Key('pagar-vehiculo-${vehiculo.idVehiculo}'),
                  onTap: () => _abrirPago(vehiculo.idVehiculo),
                  child: _MarcadorChofer(fase: fotograma),
                ),
              ),
            WidgetMarker(
              id: 'mi-ubicacion',
              position: _miUbicacion ?? _centroPorDefecto,
              size: const Size(44, 44),
              child: const _MarcadorCliente(),
            ),
          ];

          return Stack(
            children: [
              _construirMapa(
                _miUbicacion ?? _centroPorDefecto,
                marcadores,
                const <TrufiLayer>[],
              ),
              Positioned(
                left: 12,
                bottom: 12,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      _ubicacionActiva
                          ? 'Toca un vehículo para pagar • Tu ubicación en vivo'
                          : 'Toca un vehículo para pagar',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: FloatingActionButton.small(
                  heroTag: 'volver-a-ruta-pago',
                  onPressed: () => setState(() => _modoVehiculos = false),
                  child: const Icon(Icons.route),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _abrirPago(int idVehiculo) async {
    final idLinea = _idLinea;
    if (idLinea == null) return;

    TarifaViaje? tarifa;
    try {
      final detalle = await _servicio.rutaDeLinea(idLinea, esVuelta: _esVuelta);
      tarifa = detalle?.tarifa;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo calcular la tarifa: $e')),
      );
      return;
    }
    if (!mounted) return;

    final metodo = await showModalBottomSheet<MetodoPago>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MetodoPagoSheet(tarifa: tarifa),
    );
    if (metodo == null || !mounted) return;

    try {
      await _servicio.registrarPago(
        idLinea: idLinea,
        metodo: metodo,
        idVehiculo: idVehiculo,
        monto: tarifa?.monto ?? 0,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tarifa == null
                ? 'Pago registrado correctamente'
                : 'Pago registrado: ${tarifa.montoTexto}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo registrar el pago: $e')),
      );
    }
  }

  int? _idDe(Map<String, dynamic>? fila) {
    if (fila == null) return null;
    final valor = fila['id_linea'];
    if (valor is int) return valor;
    if (valor is num) return valor.toInt();
    return int.tryParse('$valor');
  }
}

class _MarcadorChofer extends StatelessWidget {
  const _MarcadorChofer({required this.fase});

  final int fase;

  @override
  Widget build(BuildContext context) {
    final escala = 1 + (fase % 4) * 0.05;
    return Transform.scale(
      scale: escala,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.amber.shade600,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.black87, width: 2),
        ),
        child: const Icon(Icons.directions_bus, color: Colors.black87),
      ),
    );
  }
}

class _MarcadorCliente extends StatelessWidget {
  const _MarcadorCliente();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE1306C), width: 3),
      ),
      child: ClipOval(
        child: Column(
          children: [
            const Expanded(child: Icon(Icons.person, size: 24)),
            Container(height: 20, color: const Color(0xFFE1306C)),
          ],
        ),
      ),
    );
  }
}

class _MetodoPagoSheet extends StatefulWidget {
  const _MetodoPagoSheet({required this.tarifa});

  final TarifaViaje? tarifa;

  @override
  State<_MetodoPagoSheet> createState() => _MetodoPagoSheetState();
}

class _MetodoPagoSheetState extends State<_MetodoPagoSheet> {
  MetodoPago _metodo = MetodoPago.qr;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Selecciona el método de pago',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('pago-total'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F1FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Total a pagar')),
                    Text(
                      widget.tarifa?.montoTexto ?? 'Sin tarifa configurada',
                      key: const Key('pago-total-monto'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (widget.tarifa case final tarifa?) ...[
                  const SizedBox(height: 4),
                  Text(
                    tarifa.detalleTexto,
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          RadioGroup<MetodoPago>(
            groupValue: _metodo,
            onChanged: (valor) {
              if (valor != null) setState(() => _metodo = valor);
            },
            child: Column(
              children: [
                RadioListTile<MetodoPago>(
                  value: MetodoPago.qr,
                  secondary: const Icon(Icons.qr_code_2_rounded),
                  title: const Text('QR'),
                  subtitle: const Text('Escanea el código del vehículo'),
                ),
                RadioListTile<MetodoPago>(
                  value: MetodoPago.tarjeta,
                  secondary: const Icon(Icons.credit_card_rounded),
                  title: const Text('Tarjeta'),
                  subtitle: const Text('Paga con tarjeta al chofer'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('pago-confirmar'),
            onPressed: widget.tarifa == null
                ? null
                : () => Navigator.of(context).pop(_metodo),
            child: const Text('Confirmar pago'),
          ),
          if (widget.tarifa == null) ...[
            const SizedBox(height: 8),
            Text(
              'Esta línea no tiene una tarifa configurada. '
              'Pide al administrador que la configure para poder pagar.',
              key: const Key('pago-sin-tarifa'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
