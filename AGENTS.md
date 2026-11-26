# AGENTS.md — mejora_programa

## Archivos autorizados para modificar

Se permite modificar exclusivamente:

- lib/admin/punto_control.dart
- lib/admin/punto_control_row.dart
- lib/control/**

Los demás archivos del proyecto son de solo lectura.

## Archivos compartidos

No modificar inicialmente:

- lib/auth/**
- lib/services/**
- lib/admin/** (excepto los dos archivos autorizados)
- supabase/**
- pubspec.yaml
- pubspec.lock

Si una funcionalidad necesita modificar un archivo compartido, explicar primero:

1. Qué funcionalidad necesita.
2. Por qué no puede reutilizar el código existente.
3. Qué otros módulos utilizan ese archivo.
4. Qué consecuencias tendría modificarlo.

Esperar autorización antes de realizar cambios.

## Protección del administrador

La vista del administrador debe conservar su funcionamiento, diseño y lógica actual.

No reconstruir ni reemplazar el panel de administrador.

El objetivo es reutilizar sus servicios y componentes sin modificar su interfaz.

## Integración con el módulo Control

El nuevo dashboard vive en `lib/control/control_dashboard.dart`. Para activarlo
en lugar del `ControlView` anterior (ubicado en `lib/auth/views.dart`, archivo
que NO se modifica automáticamente), el cambio de import y de instancia se
realiza manualmente en `lib/auth/role_home.dart` — un cambio de dos líneas que
queda fuera del alcance del agente y debe hacerlo el desarrollador.
