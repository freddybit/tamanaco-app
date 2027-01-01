"""
Workflow de SQA Estático + Dinámico en Paralelo (Equipo 4) — tamanaco-app.
Ejecuta análisis estático (flutter analyze + auditoría de seguridad/--dart-define)
y pruebas dinámicas (flutter test), devolviendo un reporte consolidado con JSON Schema.

Args esperados (opcionales):
  - spec_path: ruta relativa al spec.md con criterios Given/When/Then
  - base_branch: rama base para inspección de diff (default: "dev")
"""
import json

spec_path = args.get("spec_path", "docs/PROJECT_CONTEXT.md")
base_branch = args.get("base_branch", "dev")

SQA_SCHEMA = {
    "type": "object",
    "properties": {
        "track": {"type": "string", "enum": ["static", "dynamic"]},
        "status": {"type": "string", "enum": ["PASS", "FAIL"]},
        "passed_checks": {"type": "array", "items": {"type": "string"}},
        "defects": {"type": "array", "items": {"type": "string"}},
        "warnings": {"type": "array", "items": {"type": "string"}},
    },
    "required": ["track", "status", "passed_checks", "defects", "warnings"],
}

static_prompt = (
    f"SQA Estático — Auditoría automatizada y de seguridad en tamanaco-app (Flutter).\n"
    f"NO modifiques código de producción.\n"
    f"1. Ejecuta `flutter analyze` desde la raíz.\n"
    f"2. Revisa `git diff {base_branch}..HEAD` buscando URLs de producción hardcodeadas, tokens/secretos, "
    f"JWT en logs o almacenamiento inseguro, dynamic innecesario, o pantallas fuera del alcance PLAYER.\n"
    f"3. Devuelve JSON estricto con track='static', status='PASS' solo si defects está vacío."
)

dynamic_prompt = (
    f"SQA Dinámico — Pruebas unitarias y de widgets en tamanaco-app (Flutter).\n"
    f"1. Lee {spec_path} para mapear los criterios Given/When/Then.\n"
    f"2. Ejecuta `flutter test` desde la raíz.\n"
    f"3. Verifica que los flujos afectados tengan cobertura unitaria/widget sin regresiones.\n"
    f"4. Devuelve JSON estricto con track='dynamic', status='PASS' solo si defects está vacío."
)

phase("Parallel SQA (Static + Dynamic)")


async def run_sqa(scope):
    tracks = [
        {"role": "SQA Static Auditor", "prompt": static_prompt, "model": "pro"},
        {"role": "SQA Dynamic Runner", "prompt": dynamic_prompt, "model": "flash"},
    ]
    results = await parallel(
        tracks,
        lambda t: agent(
            t["prompt"],
            schema=SQA_SCHEMA,
            role=t["role"],
            model=t["model"],
        ),
    )
    log("Tokens consumidos en SQA:", tokens_used(scope)["total_tokens"])
    return results


results = await with_budget(
    run_sqa,
    max_tokens=4_000_000,
    max_agents=2,
    max_seconds=480,
)

overall_pass = all(r["status"] == "PASS" for r in results)
summary = {
    "overall_status": "PASS" if overall_pass else "FAIL",
    "tracks": results,
}
log("Veredicto global de SQA:", summary["overall_status"])
print(json.dumps(summary, indent=2, ensure_ascii=False))
