import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trufi/control/utils/formatters.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';

Future<TarifaLineaFormResultado?> showTarifaLineaFormDialog({
  required BuildContext context,
  required LineaTarifa linea,
  required List<TarifaGlobal> tarifasGlobales,
  required List<TarifaEfectivaPorLinea> efectivas,
}) {
  return showDialog<TarifaLineaFormResultado>(
    context: context,
    builder: (context) => _TarifaLineaFormDialog(
      linea: linea,
      tarifasGlobales: tarifasGlobales,
      efectivas: efectivas,
    ),
  );
}

class _TarifaLineaFormDialog extends StatefulWidget {
  const _TarifaLineaFormDialog({
    required this.linea,
    required this.tarifasGlobales,
    required this.efectivas,
  });

  final LineaTarifa linea;
  final List<TarifaGlobal> tarifasGlobales;
  final List<TarifaEfectivaPorLinea> efectivas;

  @override
  State<_TarifaLineaFormDialog> createState() =>
      _TarifaLineaFormDialogState();
}

class _TarifaLineaFormDialogState extends State<_TarifaLineaFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final List<TextEditingController> _controles;

  @override
  void initState() {
    super.initState();
    _controles = widget.efectivas
        .map((e) => TextEditingController(text: e.monto.toStringAsFixed(2)))
        .toList();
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

    Navigator.of(context).pop(
      TarifaLineaFormResultado(
        idLinea: widget.linea.id,
        cambios: cambios,
        tiposRestablecer: restablecer,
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
                      const Icon(Icons.confirmation_number, color: Colors.indigo),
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
                  const SizedBox(height: 12),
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
