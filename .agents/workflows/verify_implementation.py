"""
Workflow de Verificación Paralela Solo-Lectura (Equipo 3b) — tamanaco-app.
Lanza en paralelo flutter-architecture y flutter-contracts-security usando
run_workflow, valida sus veredictos contra JSON Schema y acota costo con
with_budget.

Args esperados (opcionales):
  - spec_path: ruta relativa al spec.md (ej. "docs/specs/SPEC-001-.../spec.md")
  - design_path: ruta relativa al design.md (ej. "docs/specs/SPEC-001-.../design.md")
  - base_branch: rama base para git diff (default: "dev")
"""
import json

spec_path = args.get("spec_path", "docs/PROJECT_CONTEXT.md")
design_path = args.get("design_path", "docs/PROJECT_CONTEXT.md")
base_branch = args.get("base_branch", "dev")

VERIFIER_SCHEMA = {
    "type": "object",
    "properties": {
        "verifier": {
            "type": "string",
            "enum": ["flutter-architecture", "flutter-contracts-security"],
        },
        "status": {"type": "string", "enum": ["PASS", "FAIL"]},
        "blocking_issues": {"type": "array", "items": {"type": "string"}},
        "warnings": {"type": "array", "items": {"type": "string"}},
    },
    "required": ["verifier", "status", "blocking_issues", "warnings"],
}

verifiers = [
    {
        "key": "flutter-architecture",
        "role": "Flutter Architecture Verifier (Read-Only)",
        "prompt": (
            f"Flutter Architecture Verifier — Auditoría SOLO-LECTURA de lib/.\n"
            f"NO modifiques ningún archivo.\n"
            f"1. Lee AGENTS.md, docs/ARCHITECTURE_AND_PLAN.md, {design_path} y ejecuta `git diff {base_branch}..HEAD -- lib/`.\n"
            f"2. Ejecuta `flutter analyze`.\n"
            f"3. Audita: separación MVVM (views sin lógica de negocio, view_models ChangeNotifier sin widgets ni BuildContext, "
            f"repositories desacoplan red vs caché), estados obligatorios (loading/success/empty/error), CacheBanner y OfflineGuard, "
            f"tap targets >= 44x44, soporte >= 360px, SafeArea y FontFeature.tabularFigures().\n"
            f"4. Devuelve JSON estricto con verifier='flutter-architecture', status='PASS' solo si blocking_issues está vacío."
        ),
    },
    {
        "key": "flutter-contracts-security",
        "role": "Flutter Contracts & Security Verifier (Read-Only)",
        "prompt": (
            f"Flutter Contracts & Security Verifier — Auditoría SOLO-LECTURA de contratos, alcance y seguridad.\n"
            f"NO modifiques ningún archivo.\n"
            f"1. Lee AGENTS.md, {spec_path}, {design_path} y ejecuta `git diff {base_branch}..HEAD -- lib/ test/ pubspec.yaml`.\n"
            f"2. Audita: alcance estricto Fase 1 (solo PLAYER, sin ADMIN/STAFF ni flyers de terceros), tipado estricto sin dynamic "
            f"innecesario, modelos alineados 1:1 con tamanaco-back, ausencia de URLs de producción/secretos hardcodeados "
            f"(--dart-define=API_BASE_URL), JWT solo en almacenamiento seguro, manejo 401 vs 403 vs 0/5xx y ausencia de "
            f"playerKey/profileKey arbitrarios en autoservicio.\n"
            f"3. Devuelve JSON estricto con verifier='flutter-contracts-security', status='PASS' solo si blocking_issues está vacío."
        ),
    },
]

phase("Parallel Read-Only Verification (Flutter Architecture + Contracts/Security)")


async def run_verifiers(scope):
    results = await parallel(
        verifiers,
        lambda v: agent(
            v["prompt"],
            schema=VERIFIER_SCHEMA,
            role=v["role"],
            model="pro",
        ),
    )
    log("Tokens consumidos en verificación:", tokens_used(scope)["total_tokens"])
    return results


results = await with_budget(
    run_verifiers,
    max_tokens=4_000_000,
    max_agents=2,
    max_seconds=420,
)

overall_pass = all(r["status"] == "PASS" for r in results)
summary = {
    "overall_status": "PASS" if overall_pass else "FAIL",
    "results": results,
}
log("Veredicto global de verificación:", summary["overall_status"])
print(json.dumps(summary, indent=2, ensure_ascii=False))
