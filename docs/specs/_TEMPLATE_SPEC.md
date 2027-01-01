# [SPEC-XXX] Título del Requerimiento

- **Estado**: `Borrador` | `Pendiente Gate 1` | `Aprobado` | `En Implementación` | `Completado`
- **Fecha**: YYYY-MM-DD
- **Autor / Equipo**: Equipo 1 — Análisis de Requisitos
- **Enlace Notion**: `<URL de la página o ticket en Notion>`
- **Rama objetivo**: `feature/SPEC-XXX-slug`

---

## 1. Problema y Objetivo
Describe qué necesidad del jugador (`PLAYER`) resuelve esta funcionalidad en la app móvil Flutter y el valor esperado.

## 2. Alcance (Fase 1 — Solo Jugador)
### Incluido (In Scope)
- ...

### Excluido (Out of Scope)
- Flujos `ADMIN` / `STAFF`, flyers de terceros, modificaciones en `tamanaco-back`.

## 3. Historias de Usuario
- **HU-1**: Como jugador, quiero `<acción>`, para `<beneficio>`.

## 4. Reglas de Negocio, UX y Resiliencia Offline
1. **RN-1**: ...
2. **Offline / Conectividad**: comportamiento en lectura (`CacheBanner`) y mutaciones (`OfflineGuard`).
3. **Responsive / Accesibilidad**: ancho mínimo `360px`, *tap targets* `>= 44×44 px`, `SafeArea`, `tabularFigures()`.

## 5. Criterios de Aceptación (Given / When / Then)
### Escenario 1: Flujo principal exitoso
- **Given** ...
- **When** ...
- **Then** ...

### Escenario 2: Sin conexión / Error esperado
- **Given** ...
- **When** ...
- **Then** ...

## 6. Impacto y Dependencias API
- **Módulos Flutter (`lib/features/`)**: ...
- **Endpoints `tamanaco-back` requeridos** (verificar solo lectura que existen):
  - `GET /...`

## 7. Preguntas Abiertas y Aprobación (Gate 1)
- [ ] Confirmado alcance `PLAYER` y paridad de endpoints en `tamanaco-back`.
- [ ] Sincronizado con Notion.
- [ ] **Aprobado por el usuario (Gate 1)**.
