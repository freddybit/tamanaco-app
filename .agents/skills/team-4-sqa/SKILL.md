---
name: team-4-sqa
description: >-
  Team 4 Software Quality Assurance (Static & Dynamic Testing) for
  tamanaco-app. Use after both Verifiers PASS to run flutter analyze, security
  and hardcoded-URL audits, and flutter test mapping Given/When/Then criteria.
---

# Equipo 4 — SQA (`tamanaco-app`, Estático y Dinámico)

Garantiza calidad integral del cliente móvil Flutter antes de abrir el Pull Request hacia `dev`.

## Modo de Ejecución Recomendado
Ejecuta el workflow paralelo con `run_workflow`:
- **Script**: `.agents/workflows/run_sqa_pipeline.py`
- **Args**: `{ "spec_path": "docs/specs/SPEC-XXX-<slug>/spec.md", "base_branch": "dev" }`

## 1. Pruebas Estáticas (Static SQA)
1. **Análisis estático Dart/Flutter**: `flutter analyze` → `0` errores nuevos.
2. **Auditoría de seguridad y configuración**:
   - Revisar `git diff dev...HEAD` buscando URLs de producción hardcodeadas, tokens, claves Firebase/API, logs de JWT o `dynamic` innecesario.
   - Verificar que no se hayan commiteado archivos de credenciales (`google-services.json` con secretos no deseados, `.env`, keystores, etc.) ni cambios fuera del alcance `PLAYER`.

## 2. Pruebas Dinámicas (Dynamic SQA)
1. **Tests unitarios y de widgets**:
   - Ejecutar `flutter test` y validar que todos los escenarios *Given/When/Then* del `spec.md` relevantes estén cubiertos (`ViewModel`, `Repository`, `View`).
   - Reportar cualquier fallo con comando, test afectado, esperado vs actual.

## Criterio de Salida y Retroalimentación
- Si **Static** o **Dynamic** falla: devolver reporte reproducible (`steps`, `expected`, `actual`, `file`) al Equipo 3 (`team-3-implement`) y repetir el ciclo.
- Si todo pasa **PASS**:
  1. Registrar resultados completos en `docs/BITACORA.md` (y actualizar `docs/PROJECT_CONTEXT.md` si aplica).
  2. Reportar al usuario y preparar/abrir el PR hacia `dev` con el resumen de Verificación + SQA (y cualquier brecha detectada en la API de `tamanaco-back`).
