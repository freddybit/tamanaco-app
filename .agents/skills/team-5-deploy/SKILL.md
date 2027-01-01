---
name: team-5-deploy
description: >-
  Team 5 Deployment & CI/CD (Release Manager) for tamanaco-app (Flutter). Use
  when preparing Android/iOS releases, GitHub Actions CI, --dart-define build
  configurations, Firebase FCM/APNs readiness, store checklists, or post-release
  verification.
---

# Equipo 5 — Despliegue y CI/CD (`tamanaco-app`)

Gestiona la preparación de releases móviles (Android AAB/APK e iOS IPA), el pipeline CI en GitHub Actions y las verificaciones previas a publicación en tiendas / distribución interna.

## Arquitectura de Release
- **CI**: GitHub Actions (`.github/workflows/ci.yml`) en PRs/pushes hacia `dev` y `main` (`flutter pub get`, `flutter analyze`, `flutter test`).
- **Configuración por entorno**: inyectada únicamente con `--dart-define=API_BASE_URL=...` (sin hardcodear URLs de producción).
- **Push Notifications**: Firebase Cloud Messaging (Android) + APNs vía FCM (iOS).

## Checklist Obligatorio de Release Readiness (Pre-Gate 3)
1. **CI Verde**: todas las corridas de `.github/workflows/ci.yml` en el PR hacia `dev`/`main` están en verde.
2. **Versión y Changelog**: `version` en `pubspec.yaml` (`x.y.z+build`) actualizada según el release.
3. **Configuración y Secretos**:
   - Builds generados con `--dart-define=API_BASE_URL=<prod-url>`.
   - Keystore Android / certificados y perfiles de firma iOS fuera de Git.
   - Firebase listo: `google-services.json` (Android), `GoogleService-Info.plist` y clave `.p8` APNs (iOS) configurados para producción.
4. **Paridad con Backend**: confirmar que todos los endpoints consumidos por la versión (incluido FCM/dispositivos en `tamanaco-back`) están desplegados y activos en producción.
5. **Validación en Builds de Release**:
   - Android: `flutter build appbundle --release --dart-define=API_BASE_URL=...` (o `apk` para pruebas internas).
   - iOS (en macOS): `flutter build ipa --release --dart-define=API_BASE_URL=...`.
6. **Plan de Rollback**: documentar versión previa estable y cómo detener el rollout escalonado en Play Console / TestFlight / App Store.

## Quality Gate 3 (Humano — Obligatorio)
- **Detente siempre** y presenta el Release Readiness Report + Plan de Rollback al usuario.
- **Nunca** publiques builds ni hagas merge/promoción a `main` sin aprobación explícita.

## Post-Despliegue
1. Ejecutar smoke tests en dispositivo físico (login, Mis Torneos, caché offline, notificación push, estado de cuenta solo lectura, flyer propio).
2. Registrar versión, fecha, plataforma y resultado en `docs/BITACORA.md`.
