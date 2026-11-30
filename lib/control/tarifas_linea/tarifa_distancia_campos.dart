import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';

/// Campos reutilizables para configurar una tarifa por distancia.
///
/// Se usa tanto en la tarifa global (nueva/editar) como en el formulario de
/// tarifas por línea. No incluye la geometría; el formulario por línea agrega
/// el bloque de ubicación y mapa.
class TarifaDistanciaCampos extends StatefulWidget {
  const TarifaDistanciaCampos({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final ConfigTarifaDistancia initial;
  final ValueChanged<ConfigTarifaDistancia> onChanged;

  @override
  State<TarifaDistanciaCampos> createState() => _TarifaDistanciaCamposState();
}

class _TarifaDistanciaCamposState extends State<TarifaDistanciaCampos> {
  late bool _activa;
  late ModoTarifaDistancia _modo;
  late final TextEditingController _kmCtrl;
  late final TextEditingController _idaCtrl;
  late final TextEditingController _vueltaCtrl;

  @override
  void initState() {
    super.initState();
    _activa = widget.initial.porDistancia;
    _modo = widget.initial.modo;
    _kmCtrl = TextEditingController(text: _texto(widget.initial.precioPorKm));
    _idaCtrl = TextEditingController(text: _texto(widget.initial.precioIda));
    _vueltaCtrl = TextEditingController(
      text: _texto(widget.initial.precioVuelta),
    );
  }

  @override
  void dispose() {
    _kmCtrl.dispose();
    _idaCtrl.dispose();
    _vueltaCtrl.dispose();
    super.dispose();
  }

  String _texto(double? valor) => valor == null ? '' : valor.toStringAsFixed(2);

  double? _numero(String texto) {
    final normalizado = texto.trim().replaceAll(',', '.');
    if (normalizado.isEmpty) return null;
    return double.tryParse(normalizado);
  }

  void _emitir() {
    widget.onChanged(
      ConfigTarifaDistancia(
        porDistancia: _activa,
        modo: _modo,
        precioPorKm: _numero(_kmCtrl.text),
        precioIda: _numero(_idaCtrl.text),
        precioVuelta: _numero(_vueltaCtrl.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const Key('tarifa-por-distancia'),
          contentPadding: EdgeInsets.zero,
          value: _activa,
          title: const Text('Tarifa por distancia'),
          subtitle: const Text(
            'Si está desactivada se cobra un precio unitario.',
          ),
          onChanged: (valor) {
            setState(() => _activa = valor);
            _emitir();
          },
        ),
        if (_activa) ...[
          const SizedBox(height: 4),
          Text('Modo de cálculo', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final modo in ModoTarifaDistancia.values)
                ChoiceChip(
                  key: Key('tarifa-modo-${modo.valorDb}'),
                  label: Text(modo.etiqueta),
                  selected: _modo == modo,
                  onSelected: (_) {
                    setState(() => _modo = modo);
                    _emitir();
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(_modo.descripcion, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (_modo == ModoTarifaDistancia.basePorKm)
            _campoPrecio(
              key: const Key('tarifa-precio-km'),
              controller: _kmCtrl,
              etiqueta: 'Precio por km (Bs.)',
              ayuda: 'Se suma al monto base de la tarifa.',
              validator: (valor) => validarPrecioTarifaDistancia(
                valor,
                etiqueta: 'el precio por km',
              ),
            )
          else ...[
            _campoPrecio(
              key: const Key('tarifa-precio-ida'),
              controller: _idaCtrl,
              etiqueta: 'Precio de ida (Bs.)',
              ayuda: 'Origen → destino.',
              validator: (valor) => validarPrecioTarifaDistancia(
                valor,
                etiqueta: 'el precio de ida',
              ),
            ),
            const SizedBox(height: 12),
            _campoPrecio(
              key: const Key('tarifa-precio-vuelta'),
              controller: _vueltaCtrl,
              etiqueta: 'Precio de vuelta (Bs.)',
              ayuda: 'Destino → origen.',
              validator: (valor) => validarPrecioTarifaDistancia(
                valor,
                etiqueta: 'el precio de vuelta',
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _campoPrecio({
    required Key key,
    required TextEditingController controller,
    required String etiqueta,
    required String ayuda,
    required FormFieldValidator<String> validator,
  }) {
    return TextFormField(
      key: key,
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(
        labelText: etiqueta,
        helperText: ayuda,
        prefixText: 'Bs. ',
        border: const OutlineInputBorder(),
      ),
      validator: validator,
      onChanged: (_) => _emitir(),
    );
  }
}
