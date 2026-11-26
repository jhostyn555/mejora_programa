/// Conteo de usuarios por rol a partir de una lista de perfiles.
///
/// Cada usuario se contabiliza una sola vez usando su rol actual. El total de
/// todas las categorias nunca supera la cantidad de usuarios recibidos.
Map<String, int> contarUsuariosPorRol(Iterable<Map<String, dynamic>> usuarios) {
  const roles = <String>['cliente', 'chofer', 'control', 'admin'];
  final conteo = <String, int>{for (final rol in roles) rol: 0};
  for (final usuario in usuarios) {
    final rol = (usuario['role'] as String?)?.trim().toLowerCase();
    final normalizado = rol == 'transportista' ? 'chofer' : rol;
    if (normalizado != null && conteo.containsKey(normalizado)) {
      conteo[normalizado] = conteo[normalizado]! + 1;
    }
  }
  return Map<String, int>.unmodifiable(conteo);
}
