---
name: team-2-design
description: >-
  Team 2 (Flutter Mobile Architect & UI Specifier) for tamanaco-app. Use after
  Gate 1 approval to produce MVVM technical design docs, routing, offline cache
  strategy, API contract mappings, and ADRs.
---

# Equipo 2 — Diseño y Arquitectura (`tamanaco-app`)

Convierte un `spec.md` aprobado (Gate 1) en un diseño técnico completo para Flutter/Dart (MVVM modular) antes de escribir código.

## Roles y Modelo Recomendado
- **Mobile Architect / UI Specifier** (`model: "pro"` o `inherit`).

## Procedimiento
1. **Leer contexto y spec aprobado**:
   - Lee `docs/PROJECT_CONTEXT.md`, `docs/ARCHITECTURE_AND_PLAN.md`, `docs/specs/SPEC-XXX-<slug>/spec.md` y `AGENTS.md`.
   - Inspecciona las capas en `lib/core/` y `lib/features/<modulo>/`.
2. **Diseño de Contratos y Caché (`data/` y `domain/`)**:
   - Mapea 1:1 los DTOs/Modelos Dart inmutables (`fromJson` / `toJson`, sin `dynamic` innecesario) con los contratos reales de `tamanaco-back` (solo lectura).
   - Define `RemoteService`, `LocalCacheService` (clave de caché, TTL/timestamp, indicador `isFromCache`) y `Repository`.
   - Confirma que **ninguna** operación de autoservicio envía `playerKey`/`profileKey` arbitrarios (identidad derivada del JWT).
3. **Diseño de Navegación, Estado y UI (`presentation/`)**:
   - Rutas `go_router`, `Provider` / `ChangeNotifier` (`ViewModel` sin imports de widgets ni `BuildContext`), vistas con `ListenableBuilder`.
   - Estados obligatorios: `loading`, `success`, `empty`, `error` (reintentar).
   - `CacheBanner` y `OfflineGuard` para acciones mutadoras sin conectividad.
   - Paleta dinámica de torneo (`TournamentTheme`), contraste legible, `>= 360px`, *tap targets* `>= 44×44 px`, `SafeArea` y `FontFeature.tabularFigures()`.
4. **Estrategia de Pruebas**:
   - Mapea cada *Given/When/Then* del `spec.md` a tests unitarios (`ViewModel`/`Repository`/`Model`) y widget tests (`test/`) para el Equipo 4.
5. **Documentar entregables**:
   - Crea `docs/specs/SPEC-XXX-<slug>/design.md` siguiendo `docs/specs/_TEMPLATE_DESIGN.md`.
   - Si hay una decisión arquitectónica relevante (o una nueva dependencia), crea un ADR en `docs/adr/NNNN-<slug>.md` usando `docs/adr/_TEMPLATE_ADR.md`.
   - Registra el avance en `docs/BITACORA.md`.

## Quality Gate 2 (Obligatorio)
- **Detente aquí** y presenta `design.md` (y ADRs si existen) al usuario para su aprobación explícita.
- No edites código hasta que el Gate 2 esté aprobado.
