# [DESIGN-XXX] Diseño Técnico Flutter — Título del Requerimiento

- **Spec asociado**: `docs/specs/SPEC-XXX-slug/spec.md`
- **Estado**: `Borrador` | `Pendiente Gate 2` | `Aprobado`
- **Fecha**: YYYY-MM-DD
- **Autor / Equipo**: Equipo 2 — Diseño y Arquitectura
- **ADRs relacionados**: `docs/adr/NNNN-...md` (si aplica)

---

## 1. Arquitectura MVVM y Flujo
Descripción de alto nivel y diagrama Mermaid de capas/interacción.

```mermaid
sequenceDiagram
    participant View as View (Widgets)
    participant VM as ViewModel (ChangeNotifier)
    participant Repo as Repository
    participant Cache as LocalCacheStore
    participant API as tamanaco-back API
    View->>VM: comando()
    VM->>Repo: fetch()
    Repo->>API: HTTP Request (Bearer JWT)
    API-->>Repo: JSON
    Repo->>Cache: guardar snapshot + timestamp
    Repo-->>VM: Model (isFromCache)
    VM-->>View: notifyListeners()
```

## 2. Modelos y Contratos (`domain/` y `data/`)
- **Modelos Dart inmutables (`domain/models/`)**: `fromJson` / `toJson` sin `dynamic` innecesario, alineados 1:1 con `tamanaco-back`.
- **Servicios y Repositorio (`data/`)**: endpoints, claves de caché local, manejo `isFromCache` y `ApiException` (`0`, `401`, `403`, `4xx`, `5xx`).
- **Identidad JWT**: confirmar que no se envían `playerKey`/`profileKey` arbitrarios en autoservicio.

## 3. Navegación, Estado y UI (`presentation/`)
- **Rutas (`go_router`)**: rutas nuevas/modificadas y guards.
- **ViewModel (`ChangeNotifier`)**: estados (`loading`, `success`, `empty`, `error`, `isFromCache`) y comandos.
- **Widgets / Vistas**: `ListenableBuilder`, `AsyncStateView`, `CacheBanner`, `OfflineGuard`, paleta dinámica (`TournamentTheme`), `SafeArea`, `>= 360px`, *tap targets* `>= 44×44 px`, `tabularFigures()`.

## 4. Estrategia de Pruebas (Insumo para Equipo 4 — SQA)
- **Estáticas**: `flutter analyze`, revisión de secretos/`--dart-define`.
- **Unitarias y de Widgets (`test/`)**: mapeo de escenarios *Given/When/Then* a tests de `Model`, `Repository`, `ViewModel` y `View`.

## 5. Checklist de Aprobación (Gate 2)
- [ ] Alineado con `AGENTS.md`, `docs/ARCHITECTURE_AND_PLAN.md` y `docs/PROJECT_CONTEXT.md`.
- [ ] Contratos verificados contra `tamanaco-back` (sin campos inventados ni dependencias innecesarias).
- [ ] **Aprobado por el usuario (Gate 2)**.
