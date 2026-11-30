import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trufi/control/utils/formatters.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_campos.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_mapa.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

Future<TarifaLineaFormResultado?> showTarifaLineaFormDialog({
  required BuildContext context,
  required LineaTarifa linea,
  required List<TarifaGlobal> tarifasGlobales,
  required List<TarifaEfectivaPorLinea> efectivas,
  ConfigTarifaDistanciaLinea? configuracionDistancia,
}) {
  return showDialog<TarifaLineaFormResultado>(
    context: context,
    builder: (context) => _TarifaLineaFormDialog(
      linea: linea,
      tarifasGlobales: tarifasGlobales,
      efectivas: efectivas,
      configuracionDistancia: configuracionDistancia,
    ),
  );
}

class _TarifaLineaFormDialog extends StatefulWidget {
  const _TarifaLineaFormDialog({
    required this.linea,
    required this.tarifasGlobales,
    required this.efectivas,
    this.configuracionDistancia,
  });

  final LineaTarifa linea;
  final List<TarifaGlobal> tarifasGlobales;
  final List<TarifaEfectivaPorLinea> efectivas;
  final ConfigTarifaDistanciaLinea? configuracionDistancia;

  @override
  State<_TarifaLineaFormDialog> createState() => _TarifaLineaFormDialogState();
}

class _TarifaLineaFormDialogState extends State<_TarifaLineaFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controles;

  late ConfigTarifaDistancia _config;
  late double? _latitudOrigen;
  late double? _longitudOrigen;
  late double? _latitudDestino;
  late double? _longitudDestino;
  double? _distanciaIdaKm;
  double? _distanciaVueltaKm;
  String? _errorDistancia;

  @override
  void initState() {
    super.initState();
    _controles = widget.efectivas
        .map((e) => TextEditingController(text: e.monto.toStringAsFixed(2)))
        .toList();

    final conf = widget.configuracionDistancia;
    _config = conf?.config ?? ConfigTarifaDistancia.desactivada;
    _latitudOrigen = conf?.latitudOrigen ?? widget.linea.latitudOrigen;
    _longitudOrigen = conf?.longitudOrigen ?? widget.linea.longitudOrigen;
    _latitudDestino = conf?.latitudDestino ?? widget.linea.latitudDestino;
    _longitudDestino = conf?.longitudDestino ?? widget.linea.longitudDestino;
    _recalcularDistancias();
  }

  bool get _tieneOrigenDestino =>
      esCoordenadaValida(_latitudOrigen, _longitudOrigen) &&
      esCoordenadaValida(_latitudDestino, _longitudDestino);

  void _recalcularDistancias() {
    _distanciaIdaKm = distanciaKmEntre(
      latitudOrigen: _latitudOrigen,
      longitudOrigen: _longitudOrigen,
      latitudDestino: _latitudDestino,
      longitudDestino: _longitudDestino,
    );
    _distanciaVueltaKm = distanciaKmEntre(
      latitudOrigen: _latitudDestino,
      longitudOrigen: _longitudDestino,
      latitudDestino: _latitudOrigen,
      longitudDestino: _longitudOrigen,
    );
  }

  void _actualizarConfig(ConfigTarifaDistancia config) {
    setState(() {
      _config = config;
      _errorDistancia = null;
    });
  }

  Future<void> _elegirEnMapa() async {
    final puntos = await elegirOrigenDestinoEnMapa(
      context: context,
      nombreOrigen: widget.linea.origenNombre,
      nombreDestino: widget.linea.destinoNombre,
      latitudOrigen: _latitudOrigen,
      longitudOrigen: _longitudOrigen,
      latitudDestino: _latitudDestino,
      longitudDestino: _longitudDestino,
    );
    if (puntos == null || !mounted) return;
    setState(() {
      _latitudOrigen = puntos.latitudOrigen;
      _longitudOrigen = puntos.longitudOrigen;
      _latitudDestino = puntos.latitudDestino;
      _longitudDestino = puntos.longitudDestino;
      _recalcularDistancias();
      _errorDistancia = null;
    });
  }

  Future<void> _verEnMapa() async {
    if (!_tieneOrigenDestino) return;
    await verOrigenDestinoEnMapa(
      context: context,
      nombreOrigen: widget.linea.origenNombre,
      nombreDestino: widget.linea.destinoNombre,
      latitudOrigen: _latitudOrigen!,
      longitudOrigen: _longitudOrigen!,
      latitudDestino: _latitudDestino!,
      longitudDestino: _longitudDestino!,
      distanciaIdaKm: _distanciaIdaKm,
      distanciaVueltaKm: _distanciaVueltaKm,
    );
  }

  @override
  void dispose() {
    for (final control in _controles) {
      control.dispose();
    }
    super.dispose();
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;

    final cambios = <TarifaLineaCambio>[];
    final restablecer = <String>[];

    for (var i = 0; i < widget.efectivas.length; i++) {
      final efectiva = widget.efectivas[i];
      final monto = parseMontoTarifaLinea(_controles[i].text);
      if (monto == null) continue;

      if ((monto - efectiva.montoGlobal).abs() > 0.001) {
        cambios.add(TarifaLineaCambio(tipo: efectiva.tipo, monto: monto));
      } else if (efectiva.personalizada) {
        restablecer.add(efectiva.tipo);
      }
    }

    final error = validarConfigTarifaDistancia(
      config: _config,
      tieneOrigenDestino: _tieneOrigenDestino,
      requiereUbicacion: true,
    );
    if (error != null) {
      setState(() => _errorDistancia = error);
      return;
    }

    ConfigTarifaDistanciaLinea? distancia;
    if (_config.porDistancia || widget.configuracionDistancia != null) {
      distancia = ConfigTarifaDistanciaLinea(
        idLinea: widget.linea.id,
        config: _config,
        latitudOrigen: _latitudOrigen,
        longitudOrigen: _longitudOrigen,
        latitudDestino: _latitudDestino,
        longitudDestino: _longitudDestino,
        distanciaIdaKm: _distanciaIdaKm,
        distanciaVueltaKm: _distanciaVueltaKm,
      );
    }

    Navigator.of(context).pop(
      TarifaLineaFormResultado(
        idLinea: widget.linea.id,
        cambios: cambios,
        tiposRestablecer: restablecer,
        distancia: distancia,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 640;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: ancho ? 60 : 16,
        vertical: 24,
      ),
      child: ConstrainedBox(
        key: const Key('tarifa-linea-form-constrained'),
        constraints: BoxConstraints(
          maxWidth: ancho ? 720 : double.infinity,
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(ancho ? 28 : 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.confirmation_number,
                        color: Colors.indigo,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Tarifas de ${widget.linea.nombre}',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Solo se guardarán los montos distintos a la tarifa general.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 20),
                  ...List.generate(widget.efectivas.length, _campoMonto),
                  const Divider(height: 28),
                  TarifaDistanciaCampos(
                    initial: _config,
                    onChanged: _actualizarConfig,
                  ),
                  if (_config.porDistancia) ...[
                    const SizedBox(height: 8),
                    _bloqueRecorrido(context),
                  ],
                  if (_errorDistancia != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _errorDistancia!,
                      key: const Key('tarifa-distancia-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton.icon(
                        key: const Key('tarifa-linea-guardar'),
                        onPressed: _guardar,
                        icon: const Icon(Icons.save),
                        label: const Text('Guardar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bloqueRecorrido(BuildContext context) {
    final theme = Theme.of(context);
    final tiene = _tieneOrigenDestino;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Recorrido y distancia', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        _filaRecorrido(
          contexto: 'Ida',
          desde: widget.linea.origenNombre,
          hasta: widget.linea.destinoNombre,
          distancia: _distanciaIdaKm,
        ),
        const SizedBox(height: 6),
        _filaRecorrido(
          contexto: 'Vuelta',
          desde: widget.linea.destinoNombre,
          hasta: widget.linea.origenNombre,
          distancia: _distanciaVueltaKm,
        ),
        if (!tiene) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('tarifa-distancia-sin-coordenadas'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'La línea no tiene latitud/longitud de origen y destino. '
                    'Configúralas en Líneas o selecciónalas en el mapa.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('tarifa-distancia-elegir-mapa'),
              onPressed: tiene ? _elegirEnMapa : null,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Elegir en el mapa'),
            ),
            TextButton.icon(
              key: const Key('tarifa-distancia-ver-mapa'),
              onPressed: tiene ? _verEnMapa : null,
              icon: const Icon(Icons.map_outlined),
              label: const Text('Ver en el mapa'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _filaRecorrido({
    required String contexto,
    required String desde,
    required String hasta,
    required double? distancia,
  }) {
    final origen = desde.trim().isEmpty ? 'Origen' : desde.trim();
    final destino = hasta.trim().isEmpty ? 'Destino' : hasta.trim();
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            contexto,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Expanded(
          child: Text('$origen → $destino', overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        Text(formatearDistanciaKm(distancia)),
      ],
    );
  }

  Widget _campoMonto(int indice) {
    final efectiva = widget.efectivas[indice];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        key: Key('tarifa-linea-monto-${efectiva.tipo}'),
        controller: _controles[indice],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        ],
        decoration: InputDecoration(
          labelText: '${_etiqueta(efectiva.tipo)} (Bs.)',
          helperText: 'Global: ${Formatters.bs(efectiva.montoGlobal)}',
          border: const OutlineInputBorder(),
          prefixText: 'Bs. ',
        ),
        validator: validarMontoTarifaLinea,
      ),
    );
  }

  String _etiqueta(String tipo) {
    final texto = tipo.replaceAll('_', ' ').trim();
    if (texto.isEmpty) return 'Tarifa';
    return texto[0].toUpperCase() + texto.substring(1);
  }
}
