import 'package:flutter/material.dart';
import 'package:trufi/control/utils/formatters.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_form_dialog.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_service.dart';
import 'package:trufi/control/tarifas_linea/tarifas_por_linea_carga.dart';

class TarifasPorLineaView extends StatefulWidget {
  const TarifasPorLineaView({super.key, this.repositorio});

  final TarifasPorLineaRepositorio? repositorio;

  @override
  State<TarifasPorLineaView> createState() => _TarifasPorLineaViewState();
}

class _TarifasPorLineaViewState extends State<TarifasPorLineaView> {
  late final TarifasPorLineaRepositorio _repositorio;
  DatosTarifasPorLinea? _datos;
  String? _error;
  bool _cargando = true;
  bool _guardando = false;
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _repositorio = widget.repositorio ?? SupabaseTarifasPorLineaRepositorio();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final datos = await cargarDatosTarifasPorLinea(_repositorio);
      if (!mounted) return;
      setState(() {
        _datos = datos;
        _cargando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar las tarifas por línea';
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarifas por línea'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: _guardando
          ? const Center(child: CircularProgressIndicator())
          : _buildContenido(),
    );
  }

  Widget _buildContenido() {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _buildError();

    final datos = _datos;
    if (datos == null) return _buildVacio('No hay datos disponibles');

    final lineas = _filtrar(datos.lineas);
    if (lineas.isEmpty) {
      return _buildVacio(
        datos.lineas.isEmpty
            ? 'No hay líneas disponibles'
            : 'No hay líneas que coincidan con la búsqueda',
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            key: const Key('tarifas-linea-buscar'),
            onChanged: (valor) => setState(() => _filtro = valor.trim()),
            decoration: const InputDecoration(
              labelText: 'Buscar línea',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: const Key('tarifas-linea-lista'),
            itemCount: lineas.length,
            itemBuilder: (context, indice) {
              return _LineaCard(
                linea: lineas[indice],
                resumen: _resumen(datos, lineas[indice].id),
                configuracionDistancia: datos.configuracionDe(
                  lineas[indice].id,
                ),
                onTap: () => _editar(lineas[indice]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      key: const Key('tarifas-linea-error'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_error ?? 'Error'),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('tarifas-linea-reintentar'),
            onPressed: _cargar,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  Widget _buildVacio(String mensaje) {
    return Center(key: const Key('tarifas-linea-vacio'), child: Text(mensaje));
  }

  List<LineaTarifa> _filtrar(List<LineaTarifa> lineas) {
    if (_filtro.isEmpty) return lineas;
    final texto = _filtro.toLowerCase();
    return lineas
        .where((linea) => linea.nombre.toLowerCase().contains(texto))
        .toList();
  }

  String _resumen(DatosTarifasPorLinea datos, int idLinea) {
    final efectivas = combinarTarifasPorLinea(
      globales: datos.globales,
      overrides: datos.overrides,
      idLinea: idLinea,
    );
    return efectivas
        .map((e) => '${_etiqueta(e.tipo)}: ${Formatters.bs(e.monto)}')
        .join('  ·  ');
  }

  Future<void> _editar(LineaTarifa linea) async {
    final datos = _datos;
    if (datos == null) return;

    final resultado = await showTarifaLineaFormDialog(
      context: context,
      linea: linea,
      tarifasGlobales: datos.globales,
      efectivas: combinarTarifasPorLinea(
        globales: datos.globales,
        overrides: datos.overrides,
        idLinea: linea.id,
      ),
      configuracionDistancia: datos.configuracionDe(linea.id),
    );
    if (resultado == null || !mounted) return;

    setState(() => _guardando = true);
    try {
      await _repositorio.guardarCambios(
        idLinea: resultado.idLinea,
        cambios: resultado.cambios,
        tiposRestablecer: resultado.tiposRestablecer,
        distancia: resultado.distancia,
      );
      if (!mounted) return;
      _mostrarMensaje('Tarifas de ${linea.nombre} actualizadas');
      await _cargar();
    } catch (_) {
      if (!mounted) return;
      _mostrarMensaje('No se pudieron guardar las tarifas de la línea');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _mostrarMensaje(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  String _etiqueta(String tipo) {
    final texto = tipo.replaceAll('_', ' ').trim();
    if (texto.isEmpty) return 'Tarifa';
    return texto[0].toUpperCase() + texto.substring(1);
  }
}

class _LineaCard extends StatelessWidget {
  const _LineaCard({
    required this.linea,
    required this.resumen,
    required this.onTap,
    this.configuracionDistancia,
  });

  final LineaTarifa linea;
  final String resumen;
  final VoidCallback onTap;
  final ConfigTarifaDistanciaLinea? configuracionDistancia;

  @override
  Widget build(BuildContext context) {
    final distancia = configuracionDistancia?.config;
    final activa = distancia?.porDistancia ?? false;
    return Card(
      key: Key('tarifas-linea-item-${linea.id}'),
      child: ListTile(
        leading: CircleAvatar(child: Text('${linea.id}')),
        title: Text(linea.nombre),
        subtitle: Text(resumen),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (activa)
              Container(
                key: Key('tarifas-linea-distancia-${linea.id}'),
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  distancia!.resumen,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            const Icon(Icons.edit),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
