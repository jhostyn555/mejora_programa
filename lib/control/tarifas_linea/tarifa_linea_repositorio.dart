import 'tarifa_distancia_modelo.dart';
import 'tarifa_linea_modelo.dart';

abstract class TarifasPorLineaRepositorio {
  Future<List<TarifaGlobal>> obtenerTarifasGlobales();

  Future<List<LineaTarifa>> obtenerLineas();

  Future<List<TarifaLineaOverride>> obtenerSobrescrituras({int? idLinea});

  Future<List<ConfigTarifaDistanciaLinea>> obtenerConfiguracionesDistancia();

  Future<void> guardarCambios({
    required int idLinea,
    required List<TarifaLineaCambio> cambios,
    required List<String> tiposRestablecer,
    ConfigTarifaDistanciaLinea? distancia,
  });
}
