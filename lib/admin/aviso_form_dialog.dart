import 'package:flutter/material.dart';

/// Datos que devuelve el formulario al publicar un aviso.
class AvisoFormResultado {
  const AvisoFormResultado({required this.titulo, required this.mensaje});

  final String titulo;
  final String mensaje;
}

Future<AvisoFormResultado?> showAvisoFormDialog({
  required BuildContext context,
}) {
  return showDialog<AvisoFormResultado>(
    context: context,
    builder: (_) => const AvisoFormDialog(),
  );
}

class AvisoFormDialog extends StatefulWidget {
  const AvisoFormDialog({super.key});

  @override
  State<AvisoFormDialog> createState() => _AvisoFormDialogState();
}

class _AvisoFormDialogState extends State<AvisoFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _mensaje = TextEditingController();

  @override
  void dispose() {
    _titulo.dispose();
    _mensaje.dispose();
    super.dispose();
  }

  void _publicar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      AvisoFormResultado(
        titulo: _titulo.text.trim(),
        mensaje: _mensaje.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final ancho = size.width >= 700;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: ancho ? 40 : 16,
        vertical: 24,
      ),
      child: ConstrainedBox(
        key: const Key('aviso-form-constrained'),
        constraints: BoxConstraints(
          maxWidth: ancho ? 720 : double.infinity,
          maxHeight: size.height * 0.9,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              ancho ? 28 : 20,
              ancho ? 24 : 18,
              ancho ? 28 : 20,
              16,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Publicar aviso',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('aviso-titulo'),
                    controller: _titulo,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Título',
                      hintText: 'Ej. Bloqueo en la Línea 130',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Escribe un título'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('aviso-mensaje'),
                    controller: _mensaje,
                    minLines: ancho ? 6 : 3,
                    maxLines: ancho ? 12 : 6,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'Mensaje',
                      hintText:
                          'Describe el aviso (bloqueo, ruta alterna, etc.)',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Escribe el mensaje del aviso'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      FilledButton.icon(
                        onPressed: _publicar,
                        icon: const Icon(Icons.campaign),
                        label: const Text('Publicar'),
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
}
