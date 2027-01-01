---
name: team-3-implement
description: >-
  Team 3 Implementation (Flutter / Dart MVVM) for tamanaco-app. Use after Gate
  2 approval to implement changes on a feature branch from dev following
  AGENTS.md and ARCHITECTURE_AND_PLAN.md rules.
---

# Equipo 3 — Implementación (Flutter MVVM)

Ejecuta el `design.md` aprobado (Gate 2) manteniendo la arquitectura modular MVVM, tipado estricto y resiliencia en cancha.

## Roles y Modelos Recomendados
- **Flutter Implementer** (`model: "inherit"` para lógica/arquitectura / `"flash"` para widgets simples o pruebas repetitivas): código en `lib/` y `test/`.

## Procedimiento Obligatorio
1. **Preparar rama Git**:
   - Verifica que estás sincronizado con `dev` y crea la rama `feature/SPEC-XXX-<slug>` (o `fix/...`).
   - **Nunca** hagas push directo a `main`.
2. **Orden estricto de implementación (MVVM)**:
   1. **`domain/models/`**: modelos tipados inmutables (`fromJson` / `toJson`).
   2. **`data/`**: `services/` (remoto + caché local), `dtos/` y `repositories/` (fuente única de verdad con manejo de `isFromCache` y errores tipados `ApiException`).
   3. **`presentation/view_models/`**: `ChangeNotifier` sin imports de widgets ni `BuildContext`, exponiendo estados `loading`, `success`, `empty`, `error` e `isFromCache`.
   4. **`presentation/views/` y `widgets/`**: UI limpia con `ListenableBuilder`, `AsyncStateView`, `CacheBanner`, `OfflineGuard`, `SafeArea`, `tabularFigures()`, *tap targets* `>= 44×44 px` y soporte desde `360px`.
   5. **DI y Rutas**: registrar en `Provider` / `GoRouter` si aplica.
3. **Pruebas y validación del desarrollador**:
   - Ejecuta `flutter analyze` (`0` errores nuevos).
   - Agrega/actualiza tests unitarios y de widgets en `test/` y ejecútalos con `flutter test`.
4. **Commits limpios**:
   - Usa Conventional Commits (`feat(tournaments): ...`, `fix(matches): ...`).
5. **Pasar a Verificadores**:
   - Activa inmediatamente `team-3-verify` ejecutando `.agents/workflows/verify_implementation.py`.
   - Si algún verificador devuelve `FAIL`, corrige **todos** los `blocking_issues` y re-ejecuta hasta obtener `PASS` en ambos.
6. **Bitácora**: al pasar Verificación + SQA, actualiza `docs/BITACORA.md` (y `docs/PROJECT_CONTEXT.md` si cambió arquitectura, features o deuda técnica).
