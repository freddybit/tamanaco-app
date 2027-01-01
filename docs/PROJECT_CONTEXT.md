# Contexto del Proyecto — Tamanaco Tennis Mobile (`tamanaco-app`)

> **Documento vivo**: lectura obligatoria para todos los equipos de agentes al iniciar cualquier tarea. Actualizar siempre que cambie la arquitectura, los features, las dependencias o la deuda técnica.

## 1. Resumen del Producto
Cliente móvil nativo en **Flutter / Dart** para los jugadores (**rol `PLAYER`**) de **Tamanaco Tennis Management**. Permite consultar torneos, horarios, tablas, llaves, resultados propios, directorio público, historial/rachas, flyers `9:16` propios, notificaciones push/locales y estado de cuenta (solo lectura), con resiliencia offline en cancha.

Este repositorio es un **consumidor estricto** de la API REST en `tamanaco-back` (repositorio separado). El cliente web (Admin/Staff + Portal) vive en `tamanaco-front`.

## 2. Stack Tecnológico y Dependencias Clave
| Capa | Tecnología / Paquete | Propósito |
| :--- | :--- | :--- |
| **SDK** | Flutter + Dart `^3.14.0` | Cliente nativo Android / iOS |
| **Arquitectura** | MVVM modular (`data/` · `domain/` · `presentation/`) | Guía oficial Flutter |
| **DI y Estado** | `provider` + `ChangeNotifier` / `ListenableBuilder` | Inyección simple y reactividad |
| **Navegación** | `go_router` | Routing declarativo, guards y tabs |
| **HTTP / Red** | `dio` + `connectivity_plus` | Interceptor JWT, manejo `0`/`401`/`403`/`5xx` y conectividad |
| **Almacenamiento** | `flutter_secure_storage` + `shared_preferences` | JWT seguro (Keychain/Keystore) y caché local JSON |
| **Notificaciones** | `firebase_core`, `firebase_messaging`, `flutter_local_notifications`, `timezone` | Push FCM/APNs en segundo plano + recordatorios locales |
| **Media / Share** | `image_picker`, `flutter_image_compress`, `share_plus` | Fotos de perfil y exportación/compartición de flyers PNG `9:16` |
| **UI / Tipografía** | `material_ui`, `google_fonts` (Inter), `cupertino_icons` | Tema claro/oscuro y paleta dinámica por torneo |
| **Orquestación Agentes** | `.agents/` + `AGENTS.md` | 5 equipos SDLC + `run_workflow` (Python) + Notion/GitHub |
| **CI** | `.github/workflows/ci.yml` | GitHub Actions (`flutter pub get`, `flutter analyze`, `flutter test`) |

## 3. Estructura de Módulos (`lib/`)
* `lib/core/`:
  * `config/env.dart` (`--dart-define=API_BASE_URL=...`)
  * `network/` (`dio_client.dart`, `api_exception.dart`, `connectivity_service.dart`, `json_parsers.dart`)
  * `router/app_router.dart`
  * `storage/` (`secure_token_store.dart`, `local_cache_store.dart`)
  * `theme/` (`app_theme.dart`, `theme_controller.dart`, `tournament_theme.dart`)
  * `widgets/` (`async_state_view.dart`, `cache_banner.dart`, `drill_down_filter_sheet.dart`, `main_shell_view.dart`, `offline_guard.dart`, `shimmer_skeleton.dart`, `tamanaco_app_bar.dart`, `app_network_image.dart`)
* `lib/features/` (7 módulos):
  1. `auth/`: login, restauración de sesión JWT, logout (con desregistro de token push), cambio de correo y contraseña.
  2. `tournaments/`: Mis Torneos, Explorar Torneos, detalle en *Mis partidos*, tablas con columna fija y `ExpansionTile`, matriz cruzada, llaves y paleta dinámica.
  3. `matches/`: todos los próximos partidos con filtro por torneo, resultados pendientes (autorregistro/confirmación/disputa) y flyers PNG `9:16` propios (paridad 1:1 con web).
  4. `directory/`: directorio público de jugadores (solo lectura) y ficha deportiva.
  5. `finances/`: estado de cuenta estrictamente solo lectura (sin pagos, cargos, límites de crédito ni PDFs).
  6. `profile/`: ficha propia, historial, rachas, edición con fotos de perfil, cascada estado/municipio y baja lógica.
  7. `notifications/`: recordatorios locales, alertas de pagos, diálogo previo de permisos en primer lanzamiento, servicio push FCM/APNs con display en foreground y deep links.

## 4. Gobernanza, Git y Entornos
* **Ramas**: `feature/<ID>-<slug>` (o `fix/<ID>-<slug>`) desde `dev` → PR hacia `dev` → promoción controlada a `main`.
* **Alcance Fase 1**: estrictamente rol `PLAYER` (sin módulos `ADMIN`/`STAFF` ni flyers de terceros).
* **Requisitos**: Híbrido **Notion** (`https://app.notion.com/p/44139948fd4481d8b4b1c749e1d315ff?pvs=204`) + **`docs/specs/<ID>-<slug>/spec.md`**.
* **Quality Gates humanos**: Gate 1 (Requisitos), Gate 2 (Diseño), Gate 3 (Despliegue).
* **Arquitectura detallada**: ver [docs/ARCHITECTURE_AND_PLAN.md](ARCHITECTURE_AND_PLAN.md).

## 5. Notas y Deuda Técnica Conocida
1. **Directorio `android/build/`**: puede aparecer como no rastreado tras compilaciones locales de Gradle/Android; no debe commitearse (verificar `.gitignore`).
2. **Firebase en producción**: requiere `google-services.json` (Android), `GoogleService-Info.plist` y clave `.p8` APNs (iOS) configurados por entorno, además de variables Firebase activas en `tamanaco-back`.
3. **Resiliencia offline**: continuar ampliando cobertura de pruebas unitarias y de widgets conforme se agreguen nuevos flujos.
