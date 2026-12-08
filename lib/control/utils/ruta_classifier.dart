// lib/control/utils/ruta_classifier.dart
//
// Clasificacion de rutas segun su nombre, replicando la logica del admin.
//
// El admin distingue 3 tipos de ruta comparando el `nombre_ruta` con el
// `nombre_linea`:
//   - Principal: nombre_ruta = "{nombre_linea} - Ruta ida/vuelta"
//   - Alterna:   nombre_ruta = "{nombre_linea}" (sin sufijo)
//   - Otra:      cualquier otro nombre
//
// Esto se usa para mostrar badges de color en el dialogo de rutas alternas
// y para elegir el color de la polyline al dibujar en el mapa.

import 'package:flutter/material.dart';

/// Sufijo que identifica la ruta principal de una linea.
/// Igual al usado por el admin (ver tests de admin_service).
const String kSufijoRutaPrincipal = ' - Ruta ida/vuelta';

/// Tipo de ruta segun la convencion del admin.
enum TipoRuta {
  /// Ruta principal generada por defecto (nombre con sufijo "- Ruta ida/vuelta").
  principal,

  /// Ruta alterna creada manualmente (nombre = nombre_linea sin sufijo).
  alterna,

  /// Cualquier otro nombre de ruta.
  otra,
}

/// Devuelve el tipo de una ruta segun su nombre comparado con el nombre
/// de la linea. Replica la logica del admin_service.
TipoRuta clasificarRuta({
  required String nombreRuta,
  required String nombreLinea,
}) {
  if (nombreRuta == '$nombreLinea$kSufijoRutaPrincipal') {
    return TipoRuta.principal;
  }
  if (nombreRuta == nombreLinea) {
    return TipoRuta.alterna;
  }
  return TipoRuta.otra;
}

/// Etiqueta legible para cada tipo.
String etiquetaTipoRuta(TipoRuta tipo) {
  switch (tipo) {
    case TipoRuta.principal:
      return 'Principal';
    case TipoRuta.alterna:
      return 'Alterna';
    case TipoRuta.otra:
      return 'Otra';
  }
}

/// Color sugerido para el badge de cada tipo de ruta.
Color colorTipoRuta(TipoRuta tipo) {
  switch (tipo) {
    case TipoRuta.principal:
      return const Color(0xFF1565C0); // azul oscuro
    case TipoRuta.alterna:
      return const Color(0xFFEF6C00); // naranja
    case TipoRuta.otra:
      return Colors.blueGrey;
  }
}

/// Icono sugerido para cada tipo de ruta.
IconData iconoTipoRuta(TipoRuta tipo) {
  switch (tipo) {
    case TipoRuta.principal:
      return Icons.star;
    case TipoRuta.alterna:
      return Icons.alt_route;
    case TipoRuta.otra:
      return Icons.route;
  }
}

/// Color para la polyline de cada tipo de ruta.
Color polylineColorTipoRuta(TipoRuta tipo) {
  switch (tipo) {
    case TipoRuta.principal:
      return const Color(0xFF1565C0); // azul
    case TipoRuta.alterna:
      return const Color(0xFFEF6C00); // naranja
    case TipoRuta.otra:
      return Colors.blueGrey;
  }
}
