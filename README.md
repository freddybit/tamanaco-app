# Tamanaco Tennis — Mobile App

Cliente móvil nativo desarrollado con **Flutter** y **Dart** para los jugadores de **Tamanaco Tennis Management**. Permite consultar torneos, resultados, historial y estado de cuenta desde el teléfono de forma ágil, consumiendo la misma API REST centralizada en NestJS que impulsa la plataforma web en Angular.

---

## Ecosistema y arquitectura

Este repositorio forma parte de un ecosistema multi-cliente con un único backend como fuente de verdad:

```text
┌─────────────────────────┐     ┌─────────────────────────┐
│   Web App (Angular 21)  │     │   Mobile App (Flutter)  │
│   Admin / Staff / Player│     │   Fase 1: Player        │
└───────────┬─────────────┘     └───────────┬─────────────┘
            │                               │
            └───────────────┬───────────────┘
                            ▼
            ┌───────────────────────────────┐
            │   REST API (NestJS + TypeORM) │
            │   Lógica de negocio y RBAC    │
            └───────────────┬───────────────┘
                            ▼
            ┌───────────────────────────────┐
            │   PostgreSQL                  │
            └───────────────────────────────┘
```

- **Lógica centralizada en el backend:** validaciones, reglas de competencia, progresión de llaves, estados de cuenta y permisos RBAC viven exclusivamente en la API en NestJS.
- **Cliente enfocado en experiencia nativa:** esta aplicación se encarga de la presentación, navegación, fluidez en gestos, manejo de estados y resiliencia en red.

---

## Por qué móvil y por qué Flutter

Alrededor del **90% del uso por parte de los jugadores ocurre desde el teléfono** (revisar cruces, horarios, resultados, tablas o estado de cuenta antes y después de jugar). Mantener una experiencia verdaderamente cómoda para ese contexto justifica un cliente móvil dedicado en lugar de depender únicamente de una interfaz web responsive.

Se eligió **Flutter** por:
- **Rendimiento y sensación nativa** en iOS y Android desde una sola base de código.
- **Control preciso de UI y diseño** para replicar la identidad visual de los torneos y construir vistas claras y legibles en pantalla pequeña.
- **Productividad para desarrollo individual** sin sacrificar tipado estático ni mantenibilidad (Dart).

---

## Alcance de la Fase 1

Al ser un proyecto desarrollado de forma individual, el alcance inicial está acotado estratégicamente para entregar valor real rápido y con alta calidad técnica:

### Incluido (experiencia del jugador)
- Autenticación de jugador y gestión de sesión JWT.
- Consulta de **Mis Torneos** y **Explorar Torneos** (inscritos, grupos, tabla general, llaves y partidos).
- Autorregistro y confirmación/disputa de resultados en partidos propios.
- Ficha deportiva personal, historial de partidos, rachas y directorio público de jugadores.
- Consulta de **estado de cuenta** en modo solo lectura.
- Descarga/visualización de flyers de partidos propios.

### Fuera de alcance en esta fase
- **Módulos de Administración y Staff** (creación de torneos, gestión de fases, resolución de disputas, gestión de cuentas RBAC, registro de cargos/pagos y exportaciones administrativas). Estas operaciones continúan en la aplicación web en Angular.

---

## Consideraciones de diseño: resiliencia en cancha

Un requisito técnico clave del entorno real es la **inestabilidad de la señal móvil en clubes y canchas**. La arquitectura del cliente está pensada para evolucionar hacia **caché local y lectura offline**:

- Mostrar los últimos datos conocidos (horarios, partidos propios, tablas y llaves) cuando no haya conexión o la latencia sea alta.
- Diferenciar claramente en UI entre datos actualizados, datos en caché y acciones que requieren conectividad (como reportar o confirmar un resultado).

---

## Stack tecnológico

- **Framework:** Flutter
- **Lenguaje:** Dart
- **Comunicación:** API REST sobre HTTP/HTTPS con autenticación Bearer JWT (compartida con el cliente web en Angular)
- **Entorno de ejecución:** Android / iOS

*(Las dependencias específicas de gestión de estado, cliente HTTP y almacenamiento local se irán documentando aquí conforme se incorporen en el proyecto.)*

---

## Filosofía de desarrollo

Este repositorio sigue un enfoque de ingeniería iterativo e individual:

- **Desarrollo asistido por IA con criterio propio:** utilizo herramientas de IA para acelerar la curva de sintaxis y boilerplate en un stack nuevo (Flutter/Dart), manteniendo bajo mi control el diseño de la arquitectura, las decisiones técnicas, el modelado de contratos con la API y el dominio completo de la lógica de negocio.
- **Entrega incremental:** priorizar primero el flujo completo y pulido del jugador antes de ampliar la superficie del producto.
- **Paridad de seguridad:** el cliente móvil nunca duplica ni omite reglas de autorización; confía en el aislamiento RBAC y Anti-IDOR impuesto por el backend.

---

## Configuración e instalación local

### Requisitos previos
- [Flutter SDK](https://docs.flutter.dev/get-started/install) instalado y configurado (`flutter doctor` sin bloqueantes).
- Emulador Android, simulador iOS o dispositivo físico conectado.
- Acceso a una instancia local o remota de la API REST de Tamanaco.

### 1. Clonar e instalar dependencias

```bash
git clone https://github.com/<tu-usuario>/<nombre-del-repo>.git
cd <nombre-del-repo>
flutter pub get
```

### 2. Configurar la URL de la API

El proyecto utiliza `--dart-define` para separar la configuración entre entornos sin hardcodear URLs ni commitear secretos en el repositorio.

| Entorno | Ejemplo de `API_BASE_URL` |
| :--- | :--- |
| **Local (emulador Android)** | `http://10.0.2.2:3000` |
| **Local (simulador iOS)** | `http://localhost:3000` |
| **Local (dispositivo físico en la misma red)** | `http://<IP_DE_TU_PC>:3000` |
| **Producción** | `https://<tu-dominio-api>` |

> Si en el futuro prefieres usar un archivo `.env`, asegúrate de agregar `.env` al `.gitignore` y versionar únicamente un `.env.example` sin credenciales reales.

### 3. Ejecutar la aplicación

**Contra API local (emulador Android):**
```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

**Contra API local (simulador iOS):**
```bash
flutter run --dart-define=API_BASE_URL=http://localhost:3000
```

**Contra API en producción:**
```bash
flutter run --dart-define=API_BASE_URL=https://<tu-dominio-api>
```

---

## Roadmap inicial

- [x] **Fase 1 — Core del Jugador:** arquitectura base (MVVM modular), autenticación JWT, perfil deportivo, directorio, estado de cuenta solo lectura, torneos y partidos propios.
- [x] **Fase 2 — Resiliencia en cancha (Offline-first parcial):** caché local para lectura offline de perfil, directorio, torneos, pendientes y cuenta, con indicador visual (`CacheBanner`) y `OfflineGuard`.
- [x] **Fase 3 — Experiencia enriquecida (base):** compartición nativa de flyers PNG `9:16` propios (`RepaintBoundary` + `share_plus`) y pruebas unitarias/de widgets de todos los módulos.
- [ ] **Fase 4 — Expansión operativa:** evaluación e incorporación selectiva de vistas rápidas para **Staff y Administradores** (por ejemplo, consulta y resolución ágil de disputas en cancha).

---

## Relación con el repositorio principal

- **Backend y Web Backoffice:** `tamanaco-tennis-management` (NestJS API + Angular 21 Web).
- Cualquier cambio en contratos REST, permisos RBAC o reglas de negocio se origina primero en el backend y posteriormente se integra en este cliente.
