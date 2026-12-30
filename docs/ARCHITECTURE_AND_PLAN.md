# Arquitectura y Plan de Trabajo — Tamanaco Tennis Mobile (Fase 1)

> **Propósito:** Establecer una arquitectura **modular con MVVM (Model – View – ViewModel)** —el enfoque recomendado oficialmente por Flutter— para el cliente móvil de **jugadores (`PLAYER`)**, tomando como referencia funcional y de navegación el **portal web (`front-tamanaco`)**.
>
> **Nota:** Este documento complementa [AGENTS.md](../AGENTS.md) y [README.md](../README.md). Los requisitos no funcionales (RNF) se irán detallando conforme avancemos.

---

## 1. Arquitectura elegida: Modular + MVVM (Guía oficial de Flutter)

En la documentación oficial de Flutter, **MVVM** divide cada módulo (*feature*) en responsabilidades muy claras, simples y fáciles de testear sin sobre-ingeniería:

```text
  ┌──────────────────────────────────────────────┐
  │            UI Layer (presentation/)          │
  │  View (Widgets) ◄── ListenableBuilder ──     │
  │                 ──▶ llama comandos/métodos ─►│
  │              ViewModel (ChangeNotifier)      │
  └──────────────────────┬───────────────────────┘
                         │ usa
  ┌──────────────────────▼───────────────────────┐
  │          Domain Layer (domain/, ligera)      │
  │          Model (clases Dart inmutables)      │
  └──────────────────────┬───────────────────────┘
                         │ provee
  ┌──────────────────────▼───────────────────────┐
  │              Data Layer (data/)              │
  │  Repository (decide API vs caché offline)    │
  │     ├── RemoteService (Dio / HTTP + JWT)     │
  │     └── LocalCacheService (JSON + fecha)     │
  └──────────────────────────────────────────────┘
```

### Qué hace cada pieza
- **Service (`data/services/`):** habla con el mundo exterior (API REST vía `dio`, almacenamiento seguro del JWT, caché local). No guarda estado de pantalla.
- **Repository (`data/repositories/`):** única fuente de verdad para cada feature. Convierte DTOs JSON a **Models** tipados y decide si devolver datos de red o caché offline (`isFromCache: true` + `cachedAt`).
- **Model (`domain/models/`):** clases Dart inmutables y tipadas (`fromJson` / `toJson`, sin `dynamic` innecesario) alineadas 1:1 con los contratos reales del backend.
- **ViewModel (`presentation/view_models/`):** extiende `ChangeNotifier` (nativo de Flutter). Expone el estado de la pantalla (`loading`, `success`, `empty`, `error`, `isFromCache`) y los comandos (`load()`, `submitProposal()`, `refresh()`). Nunca importa widgets ni `BuildContext`.
- **View (`presentation/views/`):** widgets limpios que solo **dibujan** el estado del `ViewModel` usando `ListenableBuilder` y delegan acciones al `ViewModel`.

### Estructura de carpetas
```text
lib/
├── main.dart                          # Arranque, carga de entorno, inyección inicial
├── app.dart                           # MaterialApp.router, tema base y localización
├── core/
│   ├── config/
│   │   └── env.dart                   # API_BASE_URL vía --dart-define
│   ├── network/
│   │   ├── dio_client.dart            # Cliente HTTP, timeouts, interceptor JWT, 401/403
│   │   ├── api_exception.dart         # Errores tipados (red/0, 401, 403, 404, 422, 5xx)
│   │   └── connectivity_service.dart  # Estado online/offline
│   ├── storage/
│   │   ├── secure_token_store.dart    # JWT en Keychain (iOS) / Keystore (Android)
│   │   └── local_cache_store.dart     # Caché local desacoplada (JSON + timestamp)
│   ├── theme/
│   │   ├── app_theme.dart             # Tokens base, tipografía, FontFeature.tabularFigures()
│   │   └── tournament_theme.dart      # Paleta dinámica (primary/secondary/tertiary) + contraste
│   ├── router/
│   │   └── app_router.dart            # GoRouter con guard de sesión y shell de navegación
│   └── widgets/
│       ├── async_state_view.dart      # loading / empty / error (+ botón reintentar)
│       ├── cache_banner.dart          # Indicador visual "En caché" vs "En vivo"
│       └── offline_guard.dart         # Deshabilita/advierte acciones mutadoras sin señal
└── features/
    ├── auth/
    │   ├── data/                      # services/, dtos/, repositories/
    │   ├── domain/                    # models/
    │   └── presentation/              # view_models/, views/, widgets/
    ├── tournaments/                   # Mis Torneos, Explorar Torneos, Detalle (grupos/matriz/tabla/llaves)
    ├── matches/                       # Resultados pendientes, propuesta/confirmación/disputa, flyers 9:16
    ├── directory/                     # Directorio público y ficha deportiva pública (solo lectura)
    ├── finances/                      # Mi Estado de Cuenta (estrictamente solo lectura)
    └── profile/                       # Ficha propia, historial, rachas, editar perfil, seguridad, baja lógica
```

### Paquetes mínimos propuestos
| Necesidad | Paquete | Por qué encaja con MVVM oficial de Flutter |
| :--- | :--- | :--- |
| **Inyección de dependencias (DI)** | `provider` | Simple, oficial y ligero: inyecta `Service`, `Repository` y `ViewModel` (`ChangeNotifierProvider`) sin boilerplate extra. |
| **Navegación** | `go_router` | Oficial de Flutter; soporta tabs (`StatefulShellRoute`), rutas con parámetros (`/tournaments/:tourKey`) y guard de sesión. |
| **HTTP + Interceptores** | `dio` | Interceptores JWT, timeouts y manejo uniforme de errores `0`/`401`/`403`/`5xx`. |
| **Almacenamiento seguro** | `flutter_secure_storage` | JWT en Keychain / Keystore (nunca texto plano ni logs). |
| **Caché local Fase 1** | `shared_preferences` | Suficiente para cachear JSONs ligeros con timestamp tras `LocalCacheStore`; fácil de migrar a `drift`/`sqflite` si crece. |
| **Conectividad** | `connectivity_plus` | Detectar pérdida de señal para mostrar `CacheBanner` y proteger mutaciones. |
| **Compartir flyers PNG** | `share_plus` | Compartir/guardar el PNG `9:16` renderizado en el dispositivo vía `RepaintBoundary`. |

> **Regla de oro del Interceptor JWT:**
> - `401` → limpiar sesión y redirigir a `/auth/login`.
> - `403` → mostrar acceso denegado **sin** cerrar sesión.
> - Error de red (`0`) o `5xx` → **nunca** cerrar sesión; permitir caché local o reintentar.

---

## 2. Paridad con la navegación web (`front-tamanaco`)

Revisado directamente (solo lectura) en `front-tamanaco/src/app/core/app.routes.ts` y `player-sidebar.html`:

### Secciones del portal del jugador en desktop/web
| Sección web | Ruta web | Icono | Notas en Flutter Mobile |
| :--- | :--- | :--- | :--- |
| **Mis Torneos** | `/portal/my-tournaments` | `trophy` | Pantalla principal tras iniciar sesión. |
| **Resultados pendientes** | `/portal/pending-results` | `check-circle` | Con **badge numérico** (`pendingCount`). |
| **Explorar Torneos** | `/portal/tournaments` | `compass` | Listado público de torneos. |
| **Detalle de Torneo** | `/portal/tournaments/:tourKey` | — | Paleta dinámica, grupos, matriz, tabla, llaves y partidos propios. |
| **Directorio** | `/portal/players` | `users` | Búsqueda y lista pública solo lectura. |
| **Ficha Deportiva** | `/portal/players/:id` | `user-circle` | Ficha pública o propia con historial y rachas. |
| **Mi Estado de Cuenta** | `/portal/account` | `wallet` | Estrictamente solo lectura (sin pagos, cargos ni PDFs). |
| **Mi Perfil y Seguridad** | `/portal/profile` | `shield` | Ver/editar perfil, cambio de correo/contraseña, baja lógica. |
| **Desconectarse** | Acción | `log-out` | Limpia JWT y vuelve a `/auth/login`. |

> *(La opción web `Vista administrador` queda **excluida** de la Fase 1 móvil por regla de alcance.)*

### Adaptación natural al teléfono (basada en el `mob-bottom-nav` web)
En la web móvil ya usas 4 accesos directos inferiores (`Mis Torneos`, `Explorar`, `Directorio`, `Cuenta`) + un menú lateral para el resto. En Flutter replicamos esa misma lógica:
- **Bottom Navigation Bar (5 o 4 tabs):**
  1. `Torneos` (`trophy`) — **Mis Torneos** / **Explorar** con *segmented control* arriba (o 2 tabs separados como en web).
  2. `Pendientes` (`check-circle`) — con badge de `pendingCount` siempre visible.
  3. `Directorio` (`users`) — directorio público de jugadores.
  4. `Cuenta` (`wallet`) — estado de cuenta solo lectura.
  5. `Perfil` (`user-circle`) — acceso directo a Mi Ficha Deportiva, Mi Perfil y Seguridad, y Cerrar sesión.
  *(Esta distribución evita el menú hamburguesa escondido y deja TODO el portal de desktop a 1 toque en el teléfono.)*

---

## 3. Mapa de endpoints reales de la API (`tamanaco-tennis-management`)

Verificados en modo solo lectura (sin cambios en el backend):

| Feature | Endpoints disponibles |
| :--- | :--- |
| **Auth** | `POST /auth/login`, `GET /auth/me`, `PATCH /auth/me/email`, `PATCH /auth/me/password` |
| **Perfil propio** | `GET /players/me`, `PATCH /players/me`, `DELETE /players/me`, `GET /players/me/matches` |
| **Directorio público** | `GET /players/directory`, `GET /players/directory/:id`, `GET /players/directory/:id/matches` |
| **Torneos (Portal)** | `GET /tournaments/portal/my`, `GET /tournaments/portal/explore`, `GET /tournaments/portal/:tourKey`, `GET /tournaments/portal/:tourKey/participants/:parKey/stats`, `GET /tournaments/my-tournaments/:tourKey/my-stats` |
| **Resultados / Propuestas** | `GET /tournaments/portal/pending-results`, `POST\|PATCH\|DELETE /tournaments/portal/:tourKey/matches/:matchKey/proposal`, `POST .../proposal/confirm`, `POST .../proposal/dispute` |
| **Tablas / Llaves (lectura)** | `GET /tournaments/:tourKey/stages`, `GET /tournaments/:tourKey/global-standings`, `GET /tournaments/:tourKey/stages/:stageKey/standings` |
| **Finanzas (solo lectura)** | `GET /finances/my-account`, `GET /finances/my-account/statement` *(no usar `/export` en Fase 1)* |
| **Catálogos auxiliares** | `GET /clubs`, `GET /place`, `GET /tennis-categories`, `GET /ranking` |
| **Flyers PNG `9:16`** | Generados en cliente con `RepaintBoundary` → PNG (misma idea que `match-flyer-renderer.util.ts` en web), **solo** para partidos propios. |

---

## 4. Plan de trabajo incremental (rama base `dev`)

Todo el trabajo inicial se integra en la rama **`dev`** (creada desde `main`), usando ramas cortas `feature/<slug>` o `fix/<slug>` cuando corresponda.

| Etapa | Entregable principal (referencia web) | Criterio de cierre |
| :--- | :--- | :--- |
| **0. Base y Fundación** | `flutter create`, estructura modular MVVM (`core/` + `features/`), `env.dart`, `dio_client.dart`, `secure_token_store.dart`, `local_cache_store.dart`, `app_theme.dart`, `go_router`, `AsyncStateView`, `CacheBanner`. | App arranca con navegación base, `flutter analyze` limpio y tests base verdes. |
| **1. Autenticación y Sesión** | Paridad con `/auth/login` + restauración `GET /auth/me` + logout + `PATCH /auth/me/email` y `PATCH /auth/me/password`. | Guards de sesión, manejo `401`/`403` vs red/`5xx`, tests de `AuthViewModel` y repo. |
| **2. Perfil Propio e Historial** | Paridad con `/portal/profile` y ficha propia (`/portal/players/:pk`): editar datos, baja lógica con confirmación, historial y rachas. | 4 estados obligatorios, `tabularFigures()`, tests unitarios/widgets. |
| **3. Directorio Público** | Paridad con `/portal/players` y `/portal/players/:id`: buscador, filtros y ficha deportiva pública (solo lectura). | Diseño `>= 360px`, tap targets `>= 44×44 px`, sin datos sensibles. |
| **4. Mis Torneos y Explorar** | Paridad con `/portal/my-tournaments`, `/portal/tournaments` y `/portal/tournaments/:tourKey`: paleta dinámica, grupos, matriz cruzada, tabla general y llaves + caché offline. | `CacheBanner` visible y lectura offline de últimos torneos consultados. |
| **5. Resultados y Disputas** | Paridad con `/portal/pending-results` + badge `pendingCount`: propuesta/edición/borrado, confirmación y disputa (Singles y Dobles) con `OfflineGuard`. | Bloqueo/aviso claro sin conexión y manejo fiel de errores de la API. |
| **6. Flyers PNG `9:16` propios** | Paridad visual con `match-flyer-modal` web: preview `9:16`, exportación PNG `RepaintBoundary`, `share_plus`. | Disponible **únicamente** en partidos propios. |
| **7. Mi Estado de Cuenta** | Paridad con `/portal/account` en modo estrictamente solo lectura (`GET /finances/my-account` y `/statement`). | Sin acciones de pago, cargo ni exportación PDF; `tabularFigures()`. |
| **8. Pulido y RNF** | Revisión de requisitos no funcionales (accesibilidad, `360px` / notch, pruebas en dispositivo físico, caché y rendimiento). | `flutter analyze` limpio, `flutter test` verde y README actualizado. |
