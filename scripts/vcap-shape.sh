#!/usr/bin/env bash
# Muestra la FORMA de VCAP_SERVICES de una app (servicio, plan, tags y nombres de claves de
# credenciales) SIN mostrar ningún valor. Úsalo en lugar de `cf env`.
# Requiere: cf CLI con sesión iniciada y jq.
set -euo pipefail

APP="${1:?uso: scripts/vcap-shape.sh <nombre-app>}"
GUID="$(cf app "$APP" --guid)"

# El JSON completo pasa sólo por el pipe; jq descarta los valores antes de imprimir.
cf curl "/v3/apps/${GUID}/env" \
  | jq '.system_env_json.VCAP_SERVICES // {}
        | with_entries(.value |= map({
            name, label, plan, tags,
            credential_keys: ((.credentials // {}) | keys)
          }))'
