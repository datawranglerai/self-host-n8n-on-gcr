#!/bin/sh
# Check a Floo deployment configuration for n8n and print the deploy steps.
#
# Floo apps are created and deployed by an agent through the Floo MCP
# server (https://api.getfloo.com/mcp) or the Floo API, not by a local
# CLI, so this script does not deploy anything itself. It validates
# floo/.env (see floo/.env.example), confirms the repo image files are
# present, and prints a secret-free summary to hand to the agent.
set -e

cd "$(dirname "$0")/.."

ENV_FILE="floo/.env"
if [ ! -f "$ENV_FILE" ]; then
  echo "Missing $ENV_FILE. Copy floo/.env.example to floo/.env and fill it in." >&2
  exit 1
fi

if [ ! -f Dockerfile ] || [ ! -f startup.sh ]; then
  echo "Dockerfile and startup.sh must exist at the repo root." >&2
  exit 1
fi

# Load the config without echoing secret values.
set -a
# shellcheck disable=SC1091
. "./$ENV_FILE"
set +a

missing=""
for var in FLOO_KEY DB_POSTGRESDB_HOST DB_POSTGRESDB_PASSWORD \
           N8N_ENCRYPTION_KEY N8N_HOST WEBHOOK_URL N8N_EDITOR_BASE_URL; do
  eval "value=\${$var:-}"
  if [ -z "$value" ]; then
    missing="$missing $var"
  fi
done
if [ -n "$missing" ]; then
  echo "These required values are empty in $ENV_FILE:$missing" >&2
  exit 1
fi

if [ "${DB_TYPE:-}" != "postgresdb" ]; then
  echo "DB_TYPE must be exactly postgresdb (not postgresql)." >&2
  exit 1
fi

echo "n8n on Floo: configuration looks ready."
echo "  Image:          root Dockerfile (startup.sh maps PORT to N8N_PORT)"
echo "  Database host:  $DB_POSTGRESDB_HOST:${DB_POSTGRESDB_PORT:-5432}"
echo "  Database:       ${DB_POSTGRESDB_DATABASE:-n8n} (user ${DB_POSTGRESDB_USER:-n8n})"
echo "  Public host:    $N8N_HOST"
echo "  Secrets:        DB_POSTGRESDB_PASSWORD and N8N_ENCRYPTION_KEY (values not printed)"
echo ""
echo "Next, ask your agent connected to the Floo MCP server"
echo "(https://api.getfloo.com/mcp, Authorization: Bearer \$FLOO_KEY) to:"
echo "  1. Create a Floo app from this repo's Dockerfile."
echo "  2. Create or attach the Floo Postgres database above."
echo "  3. Set every variable in floo/.env on the app, with the two"
echo "     secrets above stored as secrets, and deploy."
