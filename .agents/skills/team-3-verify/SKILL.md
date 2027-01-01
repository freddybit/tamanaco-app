---
name: team-3-verify
description: >-
  Team 3 Read-Only Verifiers (Flutter Architecture & Contracts/Security) for
  tamanaco-app. Use after implementation to audit both perspectives
  independently in parallel via run_workflow before SQA.
---

# Equipo 3b — Verificadores Independientes Solo-Lectura (`tamanaco-app`)

Los verificadores **NUNCA editan código**. Su único trabajo es auditar la implementación contra `spec.md`, `design.md` y `AGENTS.md`, emitiendo un veredicto estructurado (`PASS` o `FAIL`).

## Modo de Ejecución Recomendado
Ejecuta el workflow paralelo con `run_workflow`:
- **Script**: `.agents/workflows/verify_implementation.py`
- **Args**: `{ "spec_path": "docs/specs/SPEC-XXX-<slug>/spec.md", "design_path": "docs/specs/SPEC-XXX-<slug>/design.md", "base_branch": "dev" }`
- **Modelo**: `"pro"` para ambos verificadores; con tope `with_budget`.

## Checklist por Verificador

### 1. `flutter-architecture` (Solo-Lectura)
- `flutter analyze` pasa con `0` errores nuevos.
- Separación MVVM limpia: `views/` sin lógica de negocio, `view_models/` (`ChangeNotifier`) sin widgets ni `BuildContext`, `repositories/` desacoplan red vs caché.
- Estados obligatorios (`loading`, `success`, `empty`, `error` con reintentar) presentes en toda vista con red.
- Resiliencia offline: `CacheBanner` visible cuando aplica y `OfflineGuard` en acciones mutadoras.
- Diseño responsive (`>= 360px`), *tap targets* `>= 44×44 px`, `SafeArea` y `FontFeature.tabularFigures()` en tablas/marcadores/montos.

### 2. `flutter-contracts-security` (Solo-Lectura)
- Alcance estricto Fase 1 (`PLAYER`): sin flujos `ADMIN`/`STAFF` ni flyers de terceros.
- Tipado estricto (sin `dynamic` innecesario) y modelos alineados 1:1 con `tamanaco-back` (sin campos inventados).
- Sin URLs de producción, claves, tokens ni credenciales hardcodeadas (`--dart-define=API_BASE_URL=...`).
- JWT solo en almacenamiento seguro (`SecureTokenStore`), nunca en texto plano ni logs.
- Manejo correcto `401` (logout) vs `403` (acceso denegado sin logout) vs `0`/`5xx` (nunca limpiar sesión).
- Sin `playerKey`/`profileKey` arbitrarios en operaciones de autoservicio.

## Contrato de Veredicto
Cada verificador debe devolver estrictamente:
```json
{
  "verifier": "flutter-architecture | flutter-contracts-security",
  "status": "PASS | FAIL",
  "blocking_issues": ["[archivo:linea] descripción accionable"],
  "warnings": ["observaciones no bloqueantes"]
}
```
Si alguno retorna `FAIL`, el ciclo regresa automáticamente a `team-3-implement` (máx. 3 rondas) antes de pasar a `team-4-sqa`.
