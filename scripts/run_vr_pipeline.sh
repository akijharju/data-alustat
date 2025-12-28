#!/bin/bash

# Exit on any error
set -e

echo "========================================"
echo "🚀 Starting Data Pipeline Automation"
echo "========================================"

# Get the project root directory (assuming script is in scripts/)
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo "📂 Project Root: $PROJECT_ROOT"

echo "----------------------------------------"
echo "📥 Step 1: Data Ingestion (Rolling Window)"
echo "----------------------------------------"
# Runs with defaults: last 30 days fetch, cleanup >30 days old
uv run src/ingestor/vr_ingestor.py

echo "----------------------------------------"
echo "🏗️  Step 2: dbt Transformation"
echo "----------------------------------------"
cd "$PROJECT_ROOT/dbt_warehouse"
uv run dbt run
uv run dbt test
uv run dbt docs generate

echo "----------------------------------------"
echo "📊 Step 3: Start/Update dbt docs/Evidence (Docker)"
echo "----------------------------------------"
# Run in detached mode (-d) so the script finishes but Evidence stays up
# --build ensures any new changes to the container are picked up if needed
docker compose up -d

echo "========================================"
echo "✅ Pipeline Completed Successfully!"
echo "   Evidence is running at http://localhost:3000"
echo "   dbt docs (nginx) is running at http://localhost:8082"
echo "========================================"
