#!/bin/bash

# Exit on any error
set -e

echo "========================================"
echo "🍦 Starting Jäätelöauto Data Pipeline"
echo "========================================"

# Get the project root directory (assuming script is in scripts/)
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo "📂 Project Root: $PROJECT_ROOT"

# Check that the first argument exists (start date). If not, default to 7 days ago.
START_DATE=$1
if [ -z "$START_DATE" ]; then
    START_DATE=$(date -d "7 days ago" +%Y-%m-%d)
    echo "⚠️  No start date provided. Defaulting to: $START_DATE"
fi

echo "----------------------------------------"
echo "📥 Step 1: Jäätelöauto Data Ingestion"
echo "----------------------------------------"
# Fetch data for trucks 1, 2, and 3
uv run python3 src/ingestor/jaateloauto.py \
    --start_date "$START_DATE" \
    --trucks 1 2 3

echo "----------------------------------------"
echo "🏗️  Step 2: dbt Transformation & Tests"
echo "----------------------------------------"
cd "$PROJECT_ROOT/dbt_warehouse"
uv run dbt run --select tag:jaateloauto
uv run dbt test --select tag:jaateloauto

echo "----------------------------------------"
echo "📊 Step 3: Refresh Evidence"
echo "----------------------------------------"
# No manual file copying needed, Evidence reads from the shared volume
docker compose up -d evidence-process

echo "========================================"
echo "✅ Jäätelöauto Pipeline Completed!"
echo "   Dashboard: http://localhost:3000/jäätelöauto/jaateloauto"
echo "========================================"