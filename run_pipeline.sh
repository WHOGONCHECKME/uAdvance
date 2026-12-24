#!/bin/bash
# run_pipeline.sh
# ─────────────────────────────────────────────────────────────
# Runs the full uAdvance news pipeline then uploads the updated
# database to Railway.
#
# Usage (from /Users/david/GitHub/uAdvance):
#   bash run_pipeline.sh
# ─────────────────────────────────────────────────────────────

set -e  # stop immediately if any step fails

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PYTHON="$SCRIPT_DIR/dowjones-news-bot/.venv/bin/python"

echo "═══════════════════════════════════════════"
echo "  uAdvance pipeline — $(date '+%Y-%m-%d %H:%M')"
echo "═══════════════════════════════════════════"

echo ""
echo "▶  Step 1/5 — Extract article links"
"$PYTHON" "$SCRIPT_DIR/dowjones-news-bot/extract_article_links.py"

echo ""
echo "▶  Step 2/5 — Extract article content"
"$PYTHON" "$SCRIPT_DIR/dowjones-news-bot/extract_article_content.py"

echo ""
echo "▶  Step 3a/5 — Extract regulator emails"
"$PYTHON" "$SCRIPT_DIR/dowjones-news-bot/extract_regulator_emails.py"

echo ""
echo "▶  Step 3b/5 — Enrich regulator links"
"$PYTHON" "$SCRIPT_DIR/dowjones-news-bot/enrich_regulator_links.py"

echo ""
echo "▶  Step 4/5 — Summarise"
"$PYTHON" "$SCRIPT_DIR/dowjones-news-bot/summarise.py"

echo ""
echo "▶  Step 5/5 — Upload to Railway"
cd "$SCRIPT_DIR"
echo "  Checkpointing WAL..."
sqlite3 uadvance.db "PRAGMA wal_checkpoint(TRUNCATE);"
# Look up the volume so Railway doesn't stop to ask "Select a volume".
# Set RAILWAY_VOLUME to a volume name or ID to skip the lookup.
VOLUME="${RAILWAY_VOLUME:-}"
if [ -z "$VOLUME" ]; then
  VOLUME="$(railway volume list --json | "$PYTHON" -c '
import json, sys
vols = [v for v in json.load(sys.stdin)["volumes"] if not v.get("isPendingDeletion")]
if len(vols) != 1:
    names = ", ".join(v["name"] for v in vols) or "none"
    sys.exit(f"  Expected 1 Railway volume, found {len(vols)}: {names}. Set RAILWAY_VOLUME to choose one.")
print(vols[0]["id"])
')"
fi
railway volume files --volume "$VOLUME" upload uadvance.db /data/uadvance.db --overwrite

echo ""
echo "═══════════════════════════════════════════"
echo "  Done."
echo "═══════════════════════════════════════════"