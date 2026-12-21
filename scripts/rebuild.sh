#!/usr/bin/env bash
# scripts/rebuild.sh
#
# Rebuild the combined site (book + versioned schema docs) into `site/`.
#
# Mirrors what `.github/workflows/docs.yml` does in CI (minus the deploy
# step). Producers (`panschema`, `mdbook-panschema`, `mdbook-listings`,
# `mdbook-admonish`) are invoked by name and resolve via $PATH — the
# consumer story, and what CI does. A wrapper that wants this script to
# use different binaries prepends to PATH before invoking it.
#
# Called by `scripts/dev.sh` for the initial build and re-invoked on
# every file change.

set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

ts() { date '+%H:%M:%S'; }

# Every producer resolves through $PATH, here and in everything mdbook
# spawns (a shell alias never reaches either). The report names the binary
# that answered and its version, which is what catches a stale install.
hash -r 2>/dev/null || true
echo ""
echo "==> [$(ts)] Producers in use (via PATH):"
for producer in panschema mdbook-panschema mdbook-listings mdbook-admonish; do
  bin="$(command -v "$producer")" || { printf '  %-18s (not found)\n' "$producer"; continue; }
  # `|| true`: a version flag that fails would otherwise end the script
  # under `set -e`.
  ver="$("$bin" --version 2>/dev/null | head -1 || true)"
  printf '  %-18s %s at %s\n' "$producer" "${ver:-(no version)}" "$bin"
done

echo ""
echo "==> [$(ts)] Rebuild the combined site:"

# 1. Book — outputs to book/build/
(
  cd book
  # Admonish CSS is gitignored (a produced asset); generate it once if
  # missing so a fresh-clone dev loop is green — guarded because its
  # installer can rewrite book.toml (watched by dev.sh) and would risk a
  # rebuild loop. The schema-link and listings installs run every cycle
  # instead: both are idempotent on book.toml (no loop), and both bake
  # config into generated assets — a guarded schema-link install left a
  # book_link edit pointing at a stale path until the assets were
  # deleted by hand.
  [ -f mdbook-admonish.css ] || mdbook-admonish install . >/dev/null 2>&1
  mdbook-panschema install >/dev/null 2>&1
  mdbook-listings install >/dev/null 2>&1
  mdbook build
)

# 2. Versioned schema docs — site/schema/{v0.1.0,v0.2.0,main,current}/
# --edge-from-worktree: render /schema/main/ from the working tree
# rather than `git show main:schema/scimantic.yaml`, so local edits
# appear immediately. CI (.github/workflows/docs.yml) deliberately
# omits this flag so deployed docs always reflect committed state.
panschema publish --edge-from-worktree

# 3. Combine — book at site/ root, schema docs already at site/schema/
mkdir -p site
cp -r book/build/* site/

echo "==> [$(ts)] Done. Reload http://localhost:${PORT:-8000}/"
