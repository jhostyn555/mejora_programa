import 'package:flutter/material.dart';
import 'package:trufi/control/utils/formatters.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_service.dart';
import 'package:trufi/control/tarifas_linea/tarifas_por_linea_carga.dart';

class HistorialTarifasPorLineaView extends StatefulWidget {
  const HistorialTarifasPorLineaView({super.key, this.repositorio});

  final TarifasPorLineaRepositorio? repositorio;

  @override
  State<HistorialTarifasPorLineaView> createState() =>
      _HistorialTarifasPorLineaViewState();
}

class _HistorialTarifasPorLineaViewState
    extends State<HistorialTarifasPorLineaView> {
  late final TarifasPorLineaRepositorio _repositorio;
  List<LineaConCambios> _cambios = const [];
  String? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _repositorio =
        widget.repositorio ?? SupabaseTarifasPorLineaRepositorio();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final datos = await cargarDatosTarifasPorLinea(_repositorio);
      final cambios = lineasConTarifasDiferentes(
        globales: datos.globales,
        overrides: datos.overrides,
        lineas: datos.lineas,
      );
      if (!mounted) return;
      setState(() {
        _cambios = cambios;
        _cargando = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar el historial de tarifas por línea';
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de tarifas por línea')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : _buildContenido(),
    );
  }

  Widget _buildContenido() {
    if (_error != null) {
      return Center(
        key: const Key('historial-tarifas-error'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error ?? 'Error'),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('historial-tarifas-reintentar'),
              onPressed: _cargar,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (_cambios.isEmpty) {
      return const Center(
        key: Key('historial-tarifas-vacio'),
        child: Text('No hay líneas con tarifas diferentes a la general'),
      );
    }

    return ListView.builder(
      key: const Key('historial-tarifas-lista'),
      itemCount: _cambios.length,
      itemBuilder: (context, indice) {
        final cambio = _cambios[indice];
        return Card(
          key: Key('historial-tarifas-linea-${cambio.linea.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cambio.linea.nombre,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ...cambio.cambios.map(_buildCambio),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCambio(TarifaEfectivaPorLinea cambio) {
    final fecha = Formatters.fmtDate(cambio.updatedAt);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${_etiqueta(cambio.tipo)}: ${Formatters.bs(cambio.montoGlobal)} → '
        '${Formatters.bs(cambio.monto)}'
        '${fecha.isEmpty ? '' : '  ·  $fecha'}',
      ),
    );
  }

  String _etiqueta(String tipo) {
    final texto = tipo.replaceAll('_', ' ').trim();
    if (texto.isEmpty) return 'Tarifa';
    return texto[0].toUpperCase() + texto.substring(1);
  }
}
