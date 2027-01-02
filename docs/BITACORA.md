# Bitácora del Proyecto — Tamanaco Tennis Mobile (`tamanaco-app`)

> Registro cronológico inmutable de todo lo realizado en el proyecto (**entradas más recientes arriba**).
> **Regla obligatoria**: cada equipo/fase debe agregar una entrada aquí al cerrar trabajo, antes de abrir PR o pasar un Quality Gate.

## Plantilla de Entrada
```markdown
## YYYY-MM-DD — [ID-SPEC o Tarea] Título breve
- **Equipo / Fase**: (Análisis | Diseño | Implementación | Verificación | SQA | Despliegue)
- **Rama / PR**: `dev` o `feature/<ID>-<slug>` (#PR)
- **Spec / Diseño**: `docs/specs/<ID>-<slug>/spec.md` (o N/A)
- **Cambios realizados**:
  - **Core / Config**: ...
  - **Features (`lib/features/`)**: ...
  - **Tests (`test/`)**: ...
  - **Infra / Agentes**: ...
- **Decisiones tomadas**: ...
- **Brechas / Dependencias API (`tamanaco-back`)**: (Ninguna o detallar método/ruta/payload)
- **Verificación y SQA**: (resultado de `flutter analyze`, `flutter test`, verificadores)
- **Pendientes / Bloqueos**: ...
```

---

## 2027-01-02 — [TAM-6] Migración de contrato `rankingPosition` → `rankingPoints` y `lastUpdate` opcional
- **Equipo / Fase**: Implementación + Pruebas Unitarias/Widgets (`tamanaco-app`; sin cambios en `tamanaco-back`)
- **Rama / PR**: `fix/TAM-6-ranking-points-contract` (desde `dev`, sin push directo a `dev`/`main`)
- **Spec / Diseño**: Alineación con `tamanaco-back` (`feature/TAM-4-5-6-player-validations-ranking`)
- **Cambios realizados**:
  - **Modelos (`lib/features/`)**:
    - `lib/features/directory/domain/models/directory_player.dart` (`DirectoryCategory`): `rankingPosition` → `rankingPoints` + `lastUpdate?` (con fallback `json['rankingPoints'] ?? json['rankingPosition']` en `fromJson` para caché local previa; serializa `rankingPoints` y `lastUpdate` en `toJson`).
    - `lib/features/profile/domain/models/player_profile.dart` (`PlayerCategoryBadge`): `rankingPosition` → `rankingPoints` + `lastUpdate?` (con mismo fallback en ambas ramas de `fromJson`).
    - `lib/features/tournaments/domain/models/portal_tournament.dart` (`ParticipantStatsPlayer`): `rankingPosition` → `rankingPoints` (con fallback en `fromJson`).
  - **Vistas (`lib/features/`)**:
    - `lib/features/tournaments/presentation/views/participant_stats_sheet.dart`: chip de jugador actualizado de `#${pl.rankingPosition}` a `${pl.rankingPoints} pts`.
  - **Tests (`test/`)**: actualizados `test/widget_test.dart`, `test/features/directory/directory_view_model_test.dart` y `test/features/tournaments/tournaments_view_model_test.dart`.
- **Decisiones tomadas**: conservar fallback `json['rankingPoints'] ?? json['rankingPosition']` únicamente en `fromJson` para evitar que entradas antiguas de caché offline rompan la lectura durante la transición.
- **Brechas / Dependencias API (`tamanaco-back`)**: Ninguna adicional; requiere desplegar `tamanaco-back` con `feature/TAM-4-5-6-player-validations-ranking` y ejecutar `sql/apply-player-validations-ranking-update.sql` en Neon.
- **Verificación y SQA**: `flutter analyze` (`0` errores, `0` warnings; `50` avisos `info` preexistentes de deprecación `package:flutter/material.dart` → `package:material_ui/material_ui.dart`) y `flutter test` (**`117/117` tests PASSED**).
- **Pendientes / Bloqueos**: Abrir PR desde `fix/TAM-6-ranking-points-contract` hacia `dev` coordinado con `tamanaco-back` (`TAM-4/5/6`).

---

## 2027-01-02 — [TAM-11] Reordenamiento de pestañas en detalle de torneo
- **Equipo / Fase**: Implementación / Tests de Widget
- **Rama / PR**: `feature/TAM-11-tournament-tabs-order` (desde `dev`)
- **Spec / Diseño**: N/A (Sesión 2 de P-TAM-1)
- **Cambios realizados**:
  - **Vista (`lib/features/tournaments/presentation/views/tournament_detail_view.dart`)**: reordenadas pestañas de `TabBar` y vistas de `TabBarView` a `Mis partidos → Grupos → Tabla → Llaves → Inscritos`; fijado `height: 46` en cada `Tab` (>= 44×44 px); actualizado comentario descriptivo de la clase. Conservados `CacheBanner` y paleta dinámica (`TournamentTheme.fromHex`).
  - **Tests (`test/features/tournaments/tournament_detail_view_test.dart`, `test/widget_test.dart`)**: creada prueba de widget en `360×800` validando orden exacto, tap targets >= 44×44 px, navegación sin overflow por las 5 pestañas, paleta dinámica en `SliverAppBar` (`#1C47C6`) y visibilidad de `CacheBanner` cuando se sirve desde caché. Actualizada aserción de orden en `test/widget_test.dart`.
- **Decisiones tomadas**: mantener `TabBar` scrollable con `height: 46` para evitar compresión de etiquetas en pantallas desde `360px` y cumplir tap targets mínimos.
- **Brechas / Dependencias API (`tamanaco-back`)**: Ninguna.
- **Verificación y SQA**: `flutter analyze` (`0` errores, `0` warnings; `50` avisos `info` de deprecación `package:flutter/material.dart` → `package:material_ui/material_ui.dart`, `49` preexistentes + `1` en el nuevo test) y `flutter test` (`tournament_detail_view_test.dart` + `widget_test.dart`: `15/15` PASSED; resto de la suite verificado en corrida previa: `112/112` PASSED, `114` tests en verde).
- **Pendientes / Bloqueos**: Abrir PR desde `feature/TAM-11-tournament-tabs-order` hacia `dev`.

---

## 2027-01-02 — [TAM-2] Auditoría y corrección push de cargo por inscripción
- **Equipo / Fase**: Implementación / Auditoría E2E
- **Rama / PR**: `fix/TAM-2-push-registration-charge` (desde `dev`)
- **Spec / Diseño**: N/A (Sesión 2 de P-TAM-1)
- **Cambios realizados**:
  - **Dominio (`lib/features/notifications/domain/models/notification_models.dart`)**: `NotificationChannels.account` (`tamanaco_account`) elevado a `highPriority: true` (alineado con `android.priority: 'high'` y `apns-priority: '10'` de `tamanaco-back`); agregado `NotificationChannels.resolveForRemoteData()` con fallback por `type` (`charge_registered`, `payment_registered`, `account_pending_regularization`, etc.) cuando falta `channelId` en `data` (p. ej. payloads iOS).
  - **Servicio (`lib/features/notifications/data/services/push_notification_service.dart`)**: `_handleForegroundMessage` ahora usa `NotificationChannels.resolveForRemoteData(...)` para evitar caer erróneamente en `tamanaco_match_reminders` y ser silenciado por `prefs.matchReminders`.
  - **Navegación (`lib/app.dart`)**: en deep-link hacia `AppRoutes.account` (`/portal/profile/account`), reemplazada secuencia `router.go(profile) + router.push(account)` por `router.go(AppRoutes.account)` (evita duplicados en pila) y se dispara recarga de `FinancesViewModel.load()` si está disponible.
  - **Tests (`test/features/notifications/push_notification_service_test.dart`)**: agregadas pruebas de prioridad alta de `tamanaco_account`, resolución de canal con/sin `channelId`, respeto a `accountAlerts` vs `matchReminders`, deep-links `charge_registered`/`account_pending_regularization` e IDs únicos por `chargeKey`.
- **Auditoría E2E (hallazgos externos)**:
  - **Backend (`tamanaco-back`, solo lectura)**: `participations.service.ts` dispara `notifyChargeRegistered` (`type: 'charge_registered'`, `channelId: 'tamanaco_account'`, `route: '/portal/profile/account'`) y `notifyAccountPendingRegularization` (`type: 'account_pending_regularization'`). `fcm.service.ts` deshabilita el envío FCM si faltan credenciales Firebase Admin en Cloud Run (`FIREBASE_PROJECT_ID` + `FIREBASE_CLIENT_EMAIL`/`FIREBASE_PRIVATE_KEY`, o `FIREBASE_SERVICE_ACCOUNT_JSON`, o `GOOGLE_APPLICATION_CREDENTIALS`/`FIREBASE_USE_ADC=true`).
  - **Nativo Android**: `android/app/google-services.json` presente localmente (ignorado por Git; `project_id: tamanaco-f0dab`, `package_name: com.tamanaco.tamanaco_app` coincide con `applicationId`), plugin `com.google.gms.google-services` activo en `android/app/build.gradle.kts`, `AndroidManifest.xml` con `POST_NOTIFICATIONS` e ícono `ic_stat_tamanaco`.
  - **Nativo iOS (faltante)**: falta `ios/Runner/GoogleService-Info.plist`, clave `.p8` de APNs cargada en Firebase Console y capability Push Notifications (`aps-environment`) en Xcode.
- **Decisiones tomadas**: resolver el canal de foreground de manera determinística por `data.channelId` → `android.channelId` → `data.type` antes de evaluar preferencias locales.
- **Brechas / Dependencias API (`tamanaco-back`)**: Ninguna en contratos REST; verificar en Cloud Run que las variables Firebase Admin estén activas.
- **Verificación y SQA**: `flutter analyze` (`0` errores, `0` warnings; `49` avisos `info` preexistentes de deprecación `package:flutter/material.dart` → `package:material_ui/material_ui.dart`) y `flutter test` (`115/115` tests PASSED).
- **Pendientes / Bloqueos**: Configurar archivos nativos iOS (`GoogleService-Info.plist`, `.p8`, capability Push Notifications) y verificar variables Firebase Admin en Cloud Run.

---

## 2027-01-01 — [AGENTIC-SDLC] Implementación del flujo agéntico de 5 equipos en `tamanaco-app`
- **Equipo / Fase**: Infraestructura Agéntica / CI
- **Rama / PR**: `feature/agentic-sdlc-workflow` (desde `dev`)
- **Spec / Diseño**: N/A (solicitud directa del usuario)
- **Cambios realizados**:
  - **Reglas (`AGENTS.md`)**: conservadas intactas las secciones 1–7 (regla de no tocar backend, alcance `PLAYER`, MVVM, resiliencia offline, seguridad `--dart-define`, Git y filosofía) y añadida sección 8 con memoria persistente y flujo de 5 equipos SDLC; actualizadas referencias de repos a `tamanaco-back` / `tamanaco-front`.
  - **Skills (`.agents/skills/`)**: creadas las 7 skills adaptadas a Flutter/Dart (`orchestrator-sdlc`, `team-1-requirements`, `team-2-design`, `team-3-implement`, `team-3-verify`, `team-4-sqa`, `team-5-deploy`).
  - **Workflows (`.agents/workflows/`)**: creados `verify_implementation.py` (verificadores paralelos solo-lectura `flutter-architecture` + `flutter-contracts-security`) y `run_sqa_pipeline.py` (SQA estático + dinámico).
  - **Docs y Plantillas**: creados `docs/PROJECT_CONTEXT.md`, `docs/BITACORA.md`, `docs/specs/_TEMPLATE_SPEC.md`, `docs/specs/_TEMPLATE_DESIGN.md` y `docs/adr/_TEMPLATE_ADR.md`.
  - **CI**: creado `.github/workflows/ci.yml` (`flutter pub get`, `flutter analyze`, `flutter test` en PRs/pushes hacia `dev` y `main`).
- **Decisiones tomadas**: mantener intacta la arquitectura MVVM actual y los workflows independientes del backend.
- **Brechas / Dependencias API (`tamanaco-back`)**: Ninguna.
- **Verificación y SQA**: `flutter analyze` (`0` errores, `0` warnings; `49` avisos `info` preexistentes de deprecación `package:flutter/material.dart` → `package:material_ui/material_ui.dart`) y `flutter test` (`112/112` tests PASSED).
- **Pendientes / Bloqueos**: Abrir PR desde `feature/agentic-sdlc-workflow` hacia `dev`.

---

## 2026-12-31 — [PR #2] Alertas de pago, filtro drill-down e iconos de cuenta
- **Equipo / Fase**: Implementación + Merge (`f93489a` / `bdaa3bb`)
- **Cambios realizados**: agregadas alertas de pago en `notifications`, modal de filtros drill-down reutilizable (`drill_down_filter_sheet.dart`) en `matches`/`directory`, e intercambio de iconos de movimientos en `finances`.
- **Otros hitos recientes en `dev`**:
  - `1dc869d`: alineación de versiones AGP y KGP en buildscript de plugins Android.
  - `b01f3bc`: próximos partidos con filtro por torneo, gestión de fotos de perfil y cascada estado/municipio.
  - `630cf52`: solicitud de permisos de notificación en primer lanzamiento con pre-diálogo.
  - `8dfb921`: rediseño del renderer y vista previa de flyers `9:16` con paridad 1:1 con web.
  - `756d74c` (**PR #1**): integración de notificaciones push FCM/APNs (`firebase_core`, `firebase_messaging`, display foreground, deep links, hook en logout y pruebas unitarias).
