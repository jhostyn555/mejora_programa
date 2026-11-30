import 'package:trufi/control/tarifas_linea/tarifa_linea_modelo.dart';
import 'package:trufi/control/tarifas_linea/tarifa_linea_repositorio.dart';

class DatosTarifasPorLinea {
  final List<TarifaGlobal> globales;
  final List<LineaTarifa> lineas;
  final List<TarifaLineaOverride> overrides;

  const DatosTarifasPorLinea({
    required this.globales,
    required this.lineas,
    required this.overrides,
  });
}

Future<DatosTarifasPorLinea> cargarDatosTarifasPorLinea(
  TarifasPorLineaRepositorio repositorio,
) async {
  final resultados = await Future.wait([
    repositorio.obtenerTarifasGlobales(),
    repositorio.obtenerLineas(),
    repositorio.obtenerSobrescrituras(),
  ]);

  return DatosTarifasPorLinea(
    globales: resultados[0] as List<TarifaGlobal>,
    lineas: resultados[1] as List<LineaTarifa>,
    overrides: resultados[2] as List<TarifaLineaOverride>,
  );
}
