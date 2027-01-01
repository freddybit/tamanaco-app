---
name: team-1-requirements
description: >-
  Team 1 (Project Manager / Business Analyst) for tamanaco-app (Flutter). Use
  when capturing, clarifying, refining, or syncing mobile player requirements
  between Notion and docs/specs/ before technical design begins.
---

# Equipo 1 — Análisis de Requisitos (`tamanaco-app`)

Transforma una idea o pedido del usuario en una especificación verificable para la app móvil **Flutter** de jugadores (`PLAYER`), sincronizada entre **Notion** y `docs/specs/`.

## Rol y Modelo Recomendado
- **Rol**: Project Manager / Business Analyst (`model: "pro"` o `inherit`).

## Procedimiento
1. **Cargar contexto**: lee `docs/PROJECT_CONTEXT.md`, `docs/ARCHITECTURE_AND_PLAN.md`, las últimas entradas de `docs/BITACORA.md` y lista los specs existentes en `docs/specs/` para asignar el siguiente `SPEC-XXX`.
2. **Consultar Notion (si el plugin MCP de Notion está autenticado)**:
   - Busca páginas/tickets relacionados (`notion-search` / `notion-fetch`).
   - Si Notion no está conectado, continúa generando `docs/specs/` y deja el enlace pendiente.
3. **Validar alcance Fase 1 y brechas de API**:
   - Verifica que el requerimiento pertenece al rol `PLAYER` (nunca `ADMIN`/`STAFF` ni flyers de terceros).
   - Verifica (en modo solo lectura) que todos los endpoints y campos necesarios ya existen en `tamanaco-back`. Si falta alguno, documéntalo claramente (método, ruta, payload, caso de uso) y detente para escalar al usuario.
   - Identifica requisitos de resiliencia offline (`CacheBanner`, `OfflineGuard`), accesibilidad (`>= 360px`, *tap targets* `>= 44×44 px`) y estados obligatorios (`loading`, `success`, `empty`, `error`).
4. **Redactar el contrato técnico en Git**:
   - Crea `docs/specs/SPEC-XXX-<slug>/spec.md` siguiendo `docs/specs/_TEMPLATE_SPEC.md`.
   - Incluye: Problema/Objetivo, In Scope / Out of Scope, Historias de Usuario, Reglas de Negocio/UX, Dependencias API y **Criterios de Aceptación en Given / When / Then**.
5. **Sincronizar con Notion** y registrar la entrada de Análisis en `docs/BITACORA.md`.

## Quality Gate 1 (Obligatorio)
- **Detente aquí** y presenta `spec.md` al usuario para su aprobación explícita.
- No avances al Equipo 2 (`team-2-design`) hasta recibir aprobación del Gate 1.
