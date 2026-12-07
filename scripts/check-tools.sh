#!/usr/bin/env bash
# Verifica las herramientas del laboratorio. No usa ni imprime credenciales.
set -u

missing_required=0
missing_optional=0

row() { printf "%-3s %-24s %s\n" "$1" "$2" "$3"; }

check() {
  # check <obligatoria|opcional> <nombre> <comando...>
  local kind="$1" name="$2"; shift 2
  local out
  if out="$("$@" 2>&1)"; then
    row "OK" "$name" "$(printf '%s' "$out" | head -n1)"
  else
    if [ "$kind" = "obligatoria" ]; then
      row "XX" "$name" "falta o falla (obligatoria)"; missing_required=$((missing_required + 1))
    else
      row "--" "$name" "falta (opcional por ahora)"; missing_optional=$((missing_optional + 1))
    fi
  fi
}

echo "== Sistema"
check obligatoria "Linux (WSL)"        uname -sr
check obligatoria "git"                git --version

echo "== Node"
check obligatoria "node"               node -v
if command -v node >/dev/null 2>&1; then
  major="$(node -p 'process.versions.node.split(".")[0]')"
  if [ "$major" -ge 22 ]; then row "OK" "node >= 22" "v$major"; else
    row "XX" "node >= 22" "tienes v$major; usa nvm install 22"; missing_required=$((missing_required + 1)); fi
fi
check obligatoria "npm"                npm -v
check obligatoria "nest CLI"           nest --version

echo "== Cloud Foundry y MTA"
check obligatoria "cf CLI v8"          bash -c 'cf version | grep -E "version 8\."'
check obligatoria "plugin multiapps"   bash -c 'cf plugins | grep -i multiapps'
check obligatoria "mbt"                mbt --version
check obligatoria "make"               make --version

echo "== Docker"
check obligatoria "docker cliente"     docker version --format 'cliente {{.Client.Version}}'
check obligatoria "docker servidor"    docker version --format 'servidor {{.Server.Version}}'
check obligatoria "docker buildx"      docker buildx version

echo "== Utilidades"
check obligatoria "jq"                 jq --version
check obligatoria "curl"               curl --version
check opcional    "gh (GitHub CLI)"    gh --version
check opcional    "claude (Claude Code)" claude --version

echo "== Fase 4 (Cloud Connector)"
check opcional    "java (SapMachine)"  bash -c 'java -version 2>&1 | tr "\n" " " | grep -i sapmachine'

echo
echo "$missing_required obligatorias faltantes, $missing_optional opcionales faltantes."
[ "$missing_required" -eq 0 ]
