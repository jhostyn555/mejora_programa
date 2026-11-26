import 'package:flutter/material.dart';

import 'pago_datos.dart';

/// Selector reutilizable con filtro por nombre de línea.
class SelectorLinea extends StatefulWidget {
  const SelectorLinea({
    super.key,
    required this.lineas,
    required this.onSeleccionar,
    this.seleccionadaId,
  });

  final List<Map<String, dynamic>> lineas;
  final ValueChanged<Map<String, dynamic>> onSeleccionar;
  final int? seleccionadaId;

  @override
  State<SelectorLinea> createState() => _SelectorLineaState();
}

class _SelectorLineaState extends State<SelectorLinea> {
  final _controlador = TextEditingController();

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibles = filtrarLineasPorNombre(widget.lineas, _controlador.text);

    return Column(
      children: [
        TextField(
          controller: _controlador,
          decoration: const InputDecoration(
            labelText: 'Filtrar línea',
            hintText: 'Escribe el nombre o número de la línea',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: visibles.isEmpty
              ? const Center(child: Text('No hay líneas que coincidan'))
              : ListView.separated(
                  itemCount: visibles.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final linea = visibles[index];
                    final id = _idLinea(linea);
                    return ListTile(
                      leading: const Icon(Icons.directions_bus),
                      title: Text('${linea['nombre_linea']}'),
                      selected: id == widget.seleccionadaId,
                      onTap: () => widget.onSeleccionar(linea),
                    );
                  },
                ),
        ),
      ],
    );
  }

  int? _idLinea(Map<String, dynamic> linea) {
    finalValor(Map<String, dynamic> fila, String clave) {
      final valor = fila[clave];
      if (valor is int) return valor;
      if (valor is num) return valor.toInt();
      return int.tryParse('$valor');
    }

    return finalValor(linea, 'id_linea');
  }
}
