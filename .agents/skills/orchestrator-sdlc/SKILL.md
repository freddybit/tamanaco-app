---
name: orchestrator-sdlc
description: >-
  Master SDLC coordinator for tamanaco-app (Flutter/Dart Mobile App). Use when
  the user wants to run a mobile feature, bugfix, or initiative end-to-end
  across the 5 agent teams (Requirements, Design, Implementation + Verification,
  SQA, Deploy), enforcing Quality Gates, Notion/Git specs, Phase 1 PLAYER scope,
  and BITACORA/PROJECT_CONTEXT logs.
---

# Orquestador SDLC — Tamanaco Tennis Mobile (`tamanaco-app`)

Coordina los 5 equipos de agentes respetando los Quality Gates humanos, la memoria persistente del proyecto, el alcance de Fase 1 (`PLAYER`) y la prohibición estricta de tocar el backend (`tamanaco-back`).

## Regla de Inicio Obligatoria
1. Lee [docs/PROJECT_CONTEXT.md](../../../docs/PROJECT_CONTEXT.md) y las últimas entradas de [docs/BITACORA.md](../../../docs/BITACORA.md).
2. Identifica en qué fase se encuentra el requerimiento y qué `SPEC-XXX` aplica.

## Mapa de Equipos y Gates
| Fase | Skill / Workflow | Gate / Modo |
| :--- | :--- | :--- |
| **1. Análisis** | `team-1-requirements` | **GATE 1 humano obligatorio** antes de pasar a Diseño |
| **2. Diseño** | `team-2-design` | **GATE 2 humano obligatorio** antes de tocar código |
| **3. Implementación** | `team-3-implement` | Autónomo en rama `feature/<ID>-<slug>` desde `dev` |
| **3b. Verificación** | `team-3-verify` + `.agents/workflows/verify_implementation.py` | Autónomo: 2 verificadores solo-lectura en paralelo (`flutter-architecture`, `flutter-contracts-security`) hasta `PASS` (máx. 3 rondas) |
| **4. SQA** | `team-4-sqa` + `.agents/workflows/run_sqa_pipeline.py` | Autónomo: Estático (`flutter analyze` + seguridad) + Dinámico (`flutter test`); si falla devuelve a Equipo 3 |
| **5. Despliegue** | `team-5-deploy` | **GATE 3 humano obligatorio** antes de publicar builds o promover a `main` |

## Reglas de Coordinación
1. **No saltes Gates**: nunca inicies Diseño sin aprobación del `spec.md`, ni Implementación sin aprobación del `design.md`, ni Despliegue sin aprobación explícita.
2. **Prohibido tocar `tamanaco-back` o `tamanaco-front`**: si falta un endpoint o campo en la API, documéntalo y detente para que el usuario lo resuelva en el backend.
3. **Ciclo autónomo Fases 3 ↔ 4**: una vez aprobado Gate 2, ejecuta Implementación → `run_workflow` (`verify_implementation.py`) → `run_workflow` (`run_sqa_pipeline.py`). Si hay hallazgos bloqueantes, corrige y re-ejecuta hasta verde antes de reportar al usuario.
4. **Cierre obligatorio (Definition of Done)**:
   - Actualiza [docs/BITACORA.md](../../../docs/BITACORA.md) con el resumen de cambios, decisiones y resultados de Verificación/SQA.
   - Actualiza [docs/PROJECT_CONTEXT.md](../../../docs/PROJECT_CONTEXT.md) si se añadieron/modificaron features, dependencias, servicios o deuda técnica.
   - Prepara o abre el PR desde `feature/<ID>-<slug>` hacia `dev` (nunca push directo a `main`).
