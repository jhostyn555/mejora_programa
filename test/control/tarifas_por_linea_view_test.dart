import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trufi/control/tarifas_linea/historial_tarifas_por_linea_view.dart';
import 'package:trufi/control/tarifas_linea/tarifa_distancia_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';
import 'package:trufi/control/tarifas_linea/tarifas_por_linea_view.dart';

class FakeTarifasPorLineaRepositorio implements TarifasPorLineaRepositorio {
  FakeTarifasPorLineaRepositorio({
    List<TarifaGlobal>? tarifas,
    List<LineaTarifa>? lineas,
    List<TarifaLineaOverride>? overrides,
    List<ConfigTarifaDistanciaLinea>? configuracionesDistancia,
  }) : tarifas =
           tarifas ??
           [
             const TarifaGlobal(
               id: 1,
               tipo: 'normal',
               monto: 2.5,
               descripcion: 'Tarifa general',
               activo: true,
             ),
             const TarifaGlobal(
               id: 2,
               tipo: 'estudiante',
               monto: 1.5,
               descripcion: '',
               activo: true,
             ),
           ],
       lineas =
           lineas ??
           const [
             LineaTarifa(
               id: 10,
               nombre: 'Línea 10',
               descripcion: 'Norte',
               origenNombre: 'Centro',
               destinoNombre: 'Norte',
               latitudOrigen: -17.7833,
               longitudOrigen: -63.1821,
               latitudDestino: -17.7533,
               longitudDestino: -63.1621,
             ),
             LineaTarifa(id: 20, nombre: 'Línea 20', descripcion: 'Sur'),
           ],
       overrides = overrides ?? const [],
       configuracionesDistancia = configuracionesDistancia ?? const [];

  final List<TarifaGlobal> tarifas;
  final List<LineaTarifa> lineas;
  final List<TarifaLineaOverride> overrides;
  final List<ConfigTarifaDistanciaLinea> configuracionesDistancia;
  final List<Map<String, dynamic>> guardados = [];

  @override
  Future<List<TarifaGlobal>> obtenerTarifasGlobales() async => tarifas;

  @override
  Future<List<LineaTarifa>> obtenerLineas() async => lineas;

  @override
  Future<List<TarifaLineaOverride>> obtenerSobrescrituras({
    int? idLinea,
  }) async {
    if (idLinea == null) return overrides;
    return overrides.where((o) => o.idLinea == idLinea).toList();
  }

  @override
  Future<List<ConfigTarifaDistanciaLinea>>
  obtenerConfiguracionesDistancia() async => configuracionesDistancia;

  @override
  Future<void> guardarCambios({
    required int idLinea,
    required List<TarifaLineaCambio> cambios,
    required List<String> tiposRestablecer,
    ConfigTarifaDistanciaLinea? distancia,
  }) async {
    guardados.add({
      'idLinea': idLinea,
      'cambios': cambios,
      'tiposRestablecer': tiposRestablecer,
      'distancia': distancia,
    });
  }
}

Widget _app(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

Future<void> _abrirLineas(
  WidgetTester tester,
  FakeTarifasPorLineaRepositorio repo,
) async {
  await tester.pumpWidget(_app(TarifasPorLineaView(repositorio: repo)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra las líneas disponibles', (tester) async {
    final repo = FakeTarifasPorLineaRepositorio();
    await _abrirLineas(tester, repo);

    expect(find.byKey(const Key('tarifas-linea-item-10')), findsOneWidget);
    expect(find.byKey(const Key('tarifas-linea-item-20')), findsOneWidget);
    expect(find.textContaining('Normal: Bs. 2.50'), findsWidgets);
  });

  testWidgets('abre un formulario con todas las tarifas de la línea', (
    tester,
  ) async {
    final repo = FakeTarifasPorLineaRepositorio();
    await _abrirLineas(tester, repo);

    await tester.tap(find.byKey(const Key('tarifas-linea-item-10')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tarifa-linea-monto-normal')), findsOneWidget);
    expect(
      find.byKey(const Key('tarifa-linea-monto-estudiante')),
      findsOneWidget,
    );
    expect(find.textContaining('Global: Bs. 2.50'), findsOneWidget);
  });

  testWidgets('guarda solo la tarifa modificada de la línea', (tester) async {
    final repo = FakeTarifasPorLineaRepositorio();
    await _abrirLineas(tester, repo);

    await tester.tap(find.byKey(const Key('tarifas-linea-item-10')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tarifa-linea-monto-normal')),
      '3.50',
    );
    await tester.enterText(
      find.byKey(const Key('tarifa-linea-monto-estudiante')),
      '1.50',
    );
    await tester.tap(find.byKey(const Key('tarifa-linea-guardar')));
    await tester.pumpAndSettle();

    expect(repo.guardados, hasLength(1));
    expect(repo.guardados.single['idLinea'], 10);
    final cambios = repo.guardados.single['cambios'] as List<TarifaLineaCambio>;
    expect(cambios, hasLength(1));
    expect(cambios.single.tipo, 'normal');
    expect(cambios.single.monto, 3.5);
    expect(repo.guardados.single['tiposRestablecer'], isEmpty);
  });

  testWidgets('restablece la tarifa global cuando se iguala su monto', (
    tester,
  ) async {
    final repo = FakeTarifasPorLineaRepositorio(
      overrides: [
        const TarifaLineaOverride(
          idLinea: 10,
          tipo: 'normal',
          monto: 3.5,
          descripcion: '',
          updatedAt: '',
        ),
      ],
    );
    await _abrirLineas(tester, repo);

    await tester.tap(find.byKey(const Key('tarifas-linea-item-10')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tarifa-linea-monto-normal')),
      '2,50',
    );
    await tester.tap(find.byKey(const Key('tarifa-linea-guardar')));
    await tester.pumpAndSettle();

    expect(repo.guardados, hasLength(1));
    expect(repo.guardados.single['cambios'], isEmpty);
    expect(repo.guardados.single['tiposRestablecer'], ['normal']);
  });

  testWidgets('muestra error cuando el monto no es válido', (tester) async {
    final repo = FakeTarifasPorLineaRepositorio();
    await _abrirLineas(tester, repo);

    await tester.tap(find.byKey(const Key('tarifas-linea-item-10')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tarifa-linea-monto-normal')),
      '1.2.3',
    );
    await tester.tap(find.byKey(const Key('tarifa-linea-guardar')));
    await tester.pump();

    expect(find.text('El monto debe ser un número válido'), findsOneWidget);
    expect(repo.guardados, isEmpty);
  });

  testWidgets('el historial solo muestra líneas con tarifas diferentes', (
    tester,
  ) async {
    final repo = FakeTarifasPorLineaRepositorio(
      overrides: [
        const TarifaLineaOverride(
          idLinea: 10,
          tipo: 'normal',
          monto: 3.5,
          descripcion: '',
          updatedAt: '2026-11-29T10:30:00Z',
        ),
      ],
    );

    await tester.pumpWidget(
      _app(HistorialTarifasPorLineaView(repositorio: repo)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('historial-tarifas-linea-10')), findsOneWidget);
    expect(find.byKey(const Key('historial-tarifas-linea-20')), findsNothing);
    expect(find.textContaining('Bs. 3.50'), findsWidgets);
    expect(find.textContaining('2026-11-29 10:30'), findsOneWidget);
  });

  testWidgets('muestra la insignia de distancia de una línea', (tester) async {
    final repo = FakeTarifasPorLineaRepositorio(
      configuracionesDistancia: const [
        ConfigTarifaDistanciaLinea(
          idLinea: 10,
          config: ConfigTarifaDistancia(
            porDistancia: true,
            modo: ModoTarifaDistancia.basePorKm,
            precioPorKm: 2,
          ),
          latitudOrigen: -17.7833,
          longitudOrigen: -63.1821,
          latitudDestino: -17.7533,
          longitudDestino: -63.1621,
          distanciaIdaKm: 3.96,
          distanciaVueltaKm: 3.96,
        ),
      ],
    );

    await _abrirLineas(tester, repo);

    expect(find.byKey(const Key('tarifas-linea-distancia-10')), findsOneWidget);
    expect(find.textContaining('Base + Bs. 2.00/km'), findsOneWidget);
    expect(find.byKey(const Key('tarifas-linea-distancia-20')), findsNothing);
  });

  testWidgets('guarda la configuración de distancia de la línea', (
    tester,
  ) async {
    final repo = FakeTarifasPorLineaRepositorio();
    await _abrirLineas(tester, repo);

    await tester.tap(find.byKey(const Key('tarifas-linea-item-10')));
    await tester.pumpAndSettle();

    final switchDistancia = find.byKey(const Key('tarifa-por-distancia'));
    await tester.ensureVisible(switchDistancia);
    await tester.pumpAndSettle();
    await tester.tap(switchDistancia);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tarifa-precio-km')), findsOneWidget);
    expect(
      find.byKey(const Key('tarifa-distancia-elegir-mapa')),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('tarifa-precio-km')), '1,50');
    await tester.pump();

    final guardar = find.byKey(const Key('tarifa-linea-guardar'));
    await tester.ensureVisible(guardar);
    await tester.pumpAndSettle();
    await tester.tap(guardar);
    await tester.pumpAndSettle();

    expect(repo.guardados, hasLength(1));
    final distancia =
        repo.guardados.single['distancia'] as ConfigTarifaDistanciaLinea;
    expect(distancia.idLinea, 10);
    expect(distancia.config.porDistancia, isTrue);
    expect(distancia.config.modo, ModoTarifaDistancia.basePorKm);
    expect(distancia.config.precioPorKm, 1.5);
    expect(distancia.latitudOrigen, -17.7833);
    expect(distancia.latitudDestino, -17.7533);
    expect(distancia.distanciaIdaKm, isNotNull);
    expect(distancia.distanciaVueltaKm, isNotNull);
  });

  testWidgets('bloquea la tarifa por distancia sin coordenadas', (
    tester,
  ) async {
    final repo = FakeTarifasPorLineaRepositorio();
    await _abrirLineas(tester, repo);

    await tester.tap(find.byKey(const Key('tarifas-linea-item-20')));
    await tester.pumpAndSettle();

    final switchDistancia = find.byKey(const Key('tarifa-por-distancia'));
    await tester.ensureVisible(switchDistancia);
    await tester.pumpAndSettle();
    await tester.tap(switchDistancia);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('tarifa-distancia-sin-coordenadas')),
      findsOneWidget,
    );
    final elegir = tester.widget<OutlinedButton>(
      find.byKey(const Key('tarifa-distancia-elegir-mapa')),
    );
    final ver = tester.widget<TextButton>(
      find.byKey(const Key('tarifa-distancia-ver-mapa')),
    );
    expect(elegir.onPressed, isNull);
    expect(ver.onPressed, isNull);

    await tester.enterText(find.byKey(const Key('tarifa-precio-km')), '1.50');
    await tester.pump();
    final guardar = find.byKey(const Key('tarifa-linea-guardar'));
    await tester.ensureVisible(guardar);
    await tester.pumpAndSettle();
    await tester.tap(guardar);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tarifa-distancia-error')), findsOneWidget);
    expect(repo.guardados, isEmpty);
  });
}
