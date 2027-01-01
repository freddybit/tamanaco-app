# Reglas del Repositorio — Tamanaco Tennis Mobile (Flutter)

Este repositorio contiene **únicamente el cliente móvil nativo en Flutter / Dart** para los **jugadores** de **Tamanaco Tennis Management**.

---

## 1. Regla de oro: prohibido tocar el backend
- **NO modifiques, crees ni sugieras ejecutar cambios** dentro del backend (`tamanaco-back`, API NestJS, TypeORM, PostgreSQL, Neon, scripts `sql/`, Cloud Run) ni en el cliente web (`tamanaco-front`).
- Este cliente es un **consumidor estricto** de la API REST existente.
- Si una pantalla o flujo necesita un endpoint nuevo, un campo adicional en un DTO o un cambio en reglas de negocio:
  1. **No inventes campos ni simules contratos falsos** como solución definitiva.
  2. Documenta exactamente qué endpoint/campo/error falta (método, ruta, payload esperado y caso de uso).
  3. Detente e indícaselo al usuario para que lo implemente primero en el repositorio principal del backend.

---

## 2. Alcance estricto de la Fase 1 (Solo Jugador)
- **Incluido:** experiencia nativa del rol `PLAYER`:
  - Autenticación JWT y gestión de sesión.
  - Perfil deportivo propio (ver, editar, baja lógica), cambio de correo y contraseña.
  - Directorio público de jugadores (solo lectura, sin datos sensibles ni financieros).
  - **Mis Torneos** y **Explorar Torneos** (inscritos, grupos, matriz cruzada, tabla general, llaves y partidos propios).
  - Autorregistro de resultados propios con doble confirmación / disputa (Singles y Dobles).
  - Historial de partidos finalizados, estadísticas unificadas y rachas (actual y mejor).
  - Descarga/compartición de flyers PNG `9:16` **únicamente de partidos propios**.
  - Estado de cuenta en **modo estrictamente solo lectura** (sin registrar pagos, cargos ni exportar PDFs).
- **Excluido (prohibido implementar en esta fase):**
  - Pantallas o flujos de `ADMIN` / `STAFF` (gestión de cuentas RBAC, creación/edición/borrado de torneos, resolución de disputas, productos, cargos, pagos, exportaciones PDF administrativas).
  - Descarga de flyers de partidos de terceros.

---

## 3. Arquitectura y convenciones Flutter / Dart
- **Lógica centralizada en la API:** no dupliques reglas críticas de negocio, cálculos de tablas, progresión de llaves ni autorizaciones. El cliente consume y presenta los datos autoritativos del servidor.
- **Tipado estricto:** evita `dynamic` innecesario; modela respuestas y peticiones con clases/DTOs tipados (`fromJson` / `toJson`) alineados 1:1 con los contratos reales de la API.
- **Separación de capas por feature (MVVM modular):**
  - `core/`: configuración de entorno (`--dart-define`), cliente HTTP, interceptores JWT, manejo global de errores, almacenamiento seguro y tema/tokens de diseño.
  - `features/<modulo>/`:
    - `data/`: servicios remotos/locales (DataSources), DTOs y repositorios (`Repository`).
    - `domain/`: modelos tipados (`Model`) y reglas de presentación/casos de uso ligeros si aplican.
    - `presentation/`: `views/` (widgets de UI sin lógica de negocio) y `view_models/` (`ViewModel` con estado observable y comandos hacia repositorios).
- **Estados obligatorios en toda vista con red:** `loading`, `success`, `empty` y `error` (con opción de reintentar).
- **Consistencia visual y responsive:**
  - Respeta la paleta dinámica de cada torneo (`primaryColor`, `secondaryColor`, `tertiaryColor`) garantizando contraste legible.
  - Diseña pensando en pantallas desde `360px` de ancho, *tap targets* mínimos de `44×44 px` y soporte de `SafeArea` / notch.
  - Usa `tabular-nums` (`FontFeature.tabularFigures()`) para tablas, marcadores, estadísticas y montos.

---

## 4. Resiliencia en cancha (caché local / offline)
- Ten en cuenta que los jugadores consultan horarios, tablas y resultados en clubes con señal móvil inestable.
- Diseña las capas `data/` de forma desacoplada para soportar **caché local / lectura offline** (p. ej. últimos torneos, partidos propios y tablas consultadas).
- **Indicador claro en UI:** diferencia visualmente cuándo se muestran datos en caché vs. en vivo, y **deshabilita o advierte** antes de acciones mutadoras (reportar/confirmar resultados, editar perfil) si no hay conectividad.

---

## 5. Seguridad y configuración de entorno
- **Nunca hardcodees URLs de producción, claves, tokens ni credenciales** en el código fuente.
- Configura la URL base de la API mediante `--dart-define=API_BASE_URL=...` (o un `.env` ignorado por Git con su `.env.example` limpio).
- Almacena el JWT únicamente en almacenamiento seguro del dispositivo (nunca en texto plano ni en logs).
- Maneja correctamente respuestas `401`/`403` (cerrar sesión o mostrar acceso denegado sin limpiar la sesión ante errores transitorios de red `0` o `5xx`).
- Nunca envíes `playerKey`/`profileKey` arbitrarios para operaciones de autoservicio; la identidad siempre la deriva el backend del JWT.

---

## 6. Gobernanza Git y calidad
- Trabaja siempre en ramas de feature (`feature/<slug>` o `fix/<slug>`), nunca hagas push directo a `main`.
- Usa **Conventional Commits** (`feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`).
- Antes de dar por terminada una tarea:
  - Ejecuta `flutter analyze` (0 errores nuevos).
  - Ejecuta `flutter test` sobre los tests unitarios/de widgets afectados.
  - Resume claramente qué se implementó, qué archivos cambiaron y **cualquier dependencia o brecha detectada en la API** (sin haberla modificado).

---

## 7. Filosofía de trabajo (desarrollo asistido por IA)
- Explica de forma clara y concisa el porqué de las decisiones de arquitectura y cualquier patrón propio de Flutter/Dart que introduzcas.
- Prefiere soluciones simples, mantenibles e idiomáticas sin sobre-ingeniería ni librerías innecesarias; consulta antes de agregar dependencias grandes nuevas.

---

## 8. Memoria Persistente y Flujo de los 5 Equipos (SDLC Agéntico)
- **Lectura obligatoria al iniciar cualquier tarea**: lee [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md) y las últimas entradas de [docs/BITACORA.md](docs/BITACORA.md) para trabajar con el estado real de la app.
- **Cierre obligatorio (Definition of Done)**: ninguna fase ni feature se cierra sin agregar una entrada en [docs/BITACORA.md](docs/BITACORA.md) (y actualizar [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md) si cambió arquitectura, features, dependencias o deuda técnica).
- **Flujo de trabajo y Quality Gates**:
  1. **Equipo 1 — Análisis (`team-1-requirements`)**: Notion ↔ `docs/specs/<ID>-<slug>/spec.md`. **GATE 1 humano obligatorio.**
  2. **Equipo 2 — Diseño (`team-2-design`)**: `docs/specs/<ID>-<slug>/design.md` + ADRs en `docs/adr/`. **GATE 2 humano obligatorio.**
  3. **Equipo 3 — Implementación + Verificadores (`team-3-implement` / `team-3-verify`)**: implementación MVVM en `lib/` + auditoría paralela solo-lectura (`flutter-architecture`, `flutter-contracts-security`). Itera automáticamente hasta `PASS`.
  4. **Equipo 4 — SQA (`team-4-sqa`)**: análisis estático (`flutter analyze` + seguridad/`--dart-define`) y dinámico (`flutter test`). Itera automáticamente con Equipo 3 hasta pasar verde.
  5. **Equipo 5 — Despliegue (`team-5-deploy`)**: checklist de release, CI/CD, builds Android/iOS (`--dart-define`) y configuración Firebase. **GATE 3 humano obligatorio.**
