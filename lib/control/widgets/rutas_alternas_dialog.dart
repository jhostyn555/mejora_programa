// lib/control/widgets/rutas_alternas_dialog.dart
//
// Dialog para seleccionar que rutas de una linea se dibujan en el mapa.
//
// Replica conceptualmente el comportamiento del admin (ruta_alterna_linea_selector.dart)
// pero como widget nuevo bajo lib/control/, sin tocar lib/admin/.
//
// Mejoras v11:
//   - Usa el clasificador de rutas (principal / alterna / otra) igual que
//     el admin_service.
//   - Muestra badges de color segun el tipo de cada ruta.
//   - Las rutas se cargan con rutasDeLinea(idLinea) y se filtran por id_ruta.

import 'package:flutter/material.dart';

import '../../services/transit_service.dart';
import '../utils/ruta_classifier.dart';
import '../widgets/empty_state.dart';

/// Resultado de la seleccion del dialog.
/// Devuelve el conjunto de id_ruta que el usuario quiere ver en el mapa.
class SeleccionRutas {
  SeleccionRutas({
    required this.linea,
    required this.rutasActivas,
    required this.rutasInfo,
  });

  final Map<String, dynamic> linea;

  /// Conjunto de id_ruta activadas.
  final Set<int> rutasActivas;

  /// Metadata completa de cada ruta (para mostrar info sin recargar).
  final List<Map<String, dynamic>> rutasInfo;
}

/// Dialogo que muestra todas las rutas de una linea, clasificadas por tipo,
/// y permite activarlas o desactivarlas individualmente con checkboxes.
class RutasAlternasDialog extends StatefulWidget {
  const RutasAlternasDialog({
    super.key,
    required this.linea,
    required this.rutasActivasInicial,
    this.rutasPrecargadas,
  });

  final Map<String, dynamic> linea;

  /// ids de ruta que estan activadas al abrir el dialog.
  final Set<int> rutasActivasInicial;

  /// Lista de rutas ya cargadas (opcional). Si es null, se cargan con
  /// TransitService.listRoutes(idLinea) al abrir el dialog.
  final List<Map<String, dynamic>>? rutasPrecargadas;

  @override
  State<RutasAlternasDialog> createState() => _RutasAlternasDialogState();
}

class _RutasAlternasDialogState extends State<RutasAlternasDialog> {
  final TransitService _transit = TransitService();
  late Future<List<Map<String, dynamic>>> _rutas;
  late Set<int> _seleccionadas;
  late List<Map<String, dynamic>> _rutasCargadas;

  @override
  void initState() {
    super.initState();
    final idLinea = widget.linea['id_linea'];
    final idLineaInt = idLinea is int ? idLinea : int.tryParse('$idLinea') ?? 0;
    if (widget.rutasPrecargadas != null) {
      _rutasCargadas = widget.rutasPrecargadas!;
      _rutas = Future.value(_rutasCargadas);
    } else {
      _rutas = _transit.listRoutes(idLinea: idLineaInt);
    }
    _seleccionadas = Set<int>.from(widget.rutasActivasInicial);
  }

  void _toggleAll(List<Map<String, dynamic>> rutas, bool value) {
    setState(() {
      if (value) {
        _seleccionadas = rutas
            .map((r) {
              final id = r['id_ruta'];
              return id is int ? id : int.tryParse('$id') ?? -1;
            })
            .where((id) => id > 0)
            .toSet();
      } else {
        _seleccionadas.clear();
      }
    });
  }

  void _toggleOne(int idRuta, bool value) {
    setState(() {
      if (value) {
        _seleccionadas.add(idRuta);
      } else {
        _seleccionadas.remove(idRuta);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final nombreLinea = (widget.linea['nombre_linea'] as String?) ??
        'Línea ${widget.linea['id_linea']}';

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.alt_route, size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Rutas alternas',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                Text(
                  nombreLinea,
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _rutas,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 200,
                child: LoadingState(label: 'Cargando rutas…'),
              );
            }
            if (snap.hasError) {
              return SizedBox(
                height: 200,
                child: ErrorState(
                  error: snap.error!,
                  onRetry: () => Navigator.of(context).maybePop(),
                ),
              );
            }
            final list = snap.data ?? [];
            if (list.isEmpty) {
              return const SizedBox(
                height: 200,
                child: EmptyState(
                  icon: Icons.route,
                  message: 'Esta línea no tiene rutas definidas.',
                ),
              );
            }

            // Guardar lista cargada para devolverla en el resultado.
            _rutasCargadas = list;

            // Ordenar por tipo: principal, alterna, otra (igual que el admin).
            final nombreLineaStr =
                (widget.linea['nombre_linea'] as String?) ?? '';
            final ordenadas = List<Map<String, dynamic>>.from(list)
              ..sort((a, b) {
                final tipoA = clasificarRuta(
                  nombreRuta: (a['nombre_ruta'] as String?) ?? '',
                  nombreLinea: nombreLineaStr,
                );
                final tipoB = clasificarRuta(
                  nombreRuta: (b['nombre_ruta'] as String?) ?? '',
                  nombreLinea: nombreLineaStr,
                );
                return tipoA.index.compareTo(tipoB.index);
              });

            final todasSeleccionadas =
                _seleccionadas.length == ordenadas.length;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  value: todasSeleccionadas,
                  onChanged: (v) => _toggleAll(ordenadas, v ?? false),
                  title: Text(
                    todasSeleccionadas
                        ? 'Quitar todas'
                        : 'Seleccionar todas',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  secondary: const Icon(Icons.select_all),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: ordenadas.length,
                    itemBuilder: (context, i) {
                      final r = ordenadas[i];
                      final id = r['id_ruta'];
                      final idInt =
                          id is int ? id : int.tryParse('$id') ?? -1;
                      final nombre =
                          (r['nombre_ruta'] as String?) ?? 'Ruta $id';
                      final descripcion =
                          (r['descripcion_trazado'] as String?) ?? '';
                      final activo = r['activo'] == true;
                      final tipo = clasificarRuta(
                        nombreRuta: nombre,
                        nombreLinea: nombreLineaStr,
                      );
                      return CheckboxListTile(
                        value: _seleccionadas.contains(idInt),
                        onChanged: idInt > 0
                            ? (v) => _toggleOne(idInt, v ?? false)
                            : null,
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(nombre),
                            ),
                            _TipoBadge(tipo: tipo),
                          ],
                        ),
                        subtitle: Text(
                          descripcion.isEmpty
                              ? (activo ? 'Activa' : 'Inactiva')
                              : descripcion,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        secondary: Icon(
                          iconoTipoRuta(tipo),
                          color: activo
                              ? colorTipoRuta(tipo)
                              : Colors.grey,
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.check),
          label: const Text('Aplicar'),
          onPressed: () => Navigator.of(context).pop(
            SeleccionRutas(
              linea: widget.linea,
              rutasActivas: _seleccionadas,
              rutasInfo: _rutasCargadas,
            ),
          ),
        ),
      ],
    );
  }
}

/// Badge de color que muestra el tipo de ruta.
class _TipoBadge extends StatelessWidget {
  const _TipoBadge({required this.tipo});
  final TipoRuta tipo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colorTipoRuta(tipo).withValues(alpha: 0.15),
        border: Border.all(color: colorTipoRuta(tipo), width: 1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        etiquetaTipoRuta(tipo),
        style: TextStyle(
          color: colorTipoRuta(tipo),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
