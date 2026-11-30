import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/admin/parada.dart';
import 'package:trufi/admin/ruta_preview.dart';
import 'package:trufi/control/resumen_mapa_ruta.dart';

RutaPreview _preview({
  required List<ParadaInput> paradas,
  double? latitudOrigen = -17.0,
  double? longitudOrigen = -66.0,
  double? latitudDestino = -17.0,
  double? longitudDestino = -66.02,
}) {
  return construirRutaPreview(
    nombreLinea: 'MiniBus 270',
    origenNombre: 'Plaza Tarija',
    destinoNombre: 'Avenida Pantaleón Dalence',
    latitudOrigen: latitudOrigen,
    longitudOrigen: longitudOrigen,
    latitudDestino: latitudDestino,
    longitudDestino: longitudDestino,
    paradas: paradas,
  );
}

void main() {
  test('calcula la distancia de ida y la cantidad de paradas', () {
    final resumen = calcularResumenMapaRuta(
      _preview(
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.0, longitud: -66.01),
        ],
      ),
    );

    expect(resumen.cantidadParadas, 1);
    expect(resumen.distanciaKm, closeTo(2.13, 0.05));
    expect(resumen.distanciaTexto, '2.1 km');
  });

  test('ignora coordenadas fuera de rango al calcular la distancia', () {
    final resumen = calcularResumenMapaRuta(
      _preview(
        paradas: const [
          ParadaInput(nombre: 'Parada A', latitud: -17.0, longitud: -66.01),
        ],
        latitudOrigen: 200,
        longitudOrigen: -66.0,
      ),
    );

    expect(resumen.cantidadParadas, 1);
    expect(resumen.distanciaKm, closeTo(1.06, 0.05));
  });

  test('descarta coordenadas no finitas', () {
    for (final valor in [
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ]) {
      final resumen = calcularResumenMapaRuta(
        _preview(
          paradas: [
            ParadaInput(
              nombre: 'Parada inválida',
              latitud: valor,
              longitud: valor,
            ),
          ],
        ),
      );

      expect(resumen.distanciaKm.isFinite, isTrue);
      expect(resumen.distanciaKm, closeTo(2.13, 0.05));
    }
  });

  testWidgets('muestra distancia y paradas en la vista compacta', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ResumenMapaRutaView(
            resumen: ResumenMapaRuta(distanciaKm: 8.4, cantidadParadas: 3),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('resumen-ruta-distancia')), findsOneWidget);
    expect(find.text('Distancia: 8.4 km'), findsOneWidget);
    expect(find.byKey(const Key('resumen-ruta-paradas')), findsOneWidget);
    expect(find.text('Paradas: 3'), findsOneWidget);
  });

  testWidgets('superpone el resumen sobre el mapa del picker', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ResumenMapaRutaOverlay(
            preview: _preview(
              paradas: const [
                ParadaInput(
                  nombre: 'Parada A',
                  latitud: -17.0,
                  longitud: -66.01,
                ),
              ],
            ),
            child: const Placeholder(key: Key('mapa-picker')),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('mapa-picker')), findsOneWidget);
    expect(find.byKey(const Key('resumen-ruta-distancia')), findsOneWidget);
    expect(find.byKey(const Key('resumen-ruta-paradas')), findsOneWidget);
  });
}
