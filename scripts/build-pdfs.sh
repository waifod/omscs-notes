#!/usr/bin/env bash
# Rebuild <course>/pdf/<name>.pdf for every notes file, CREDITS.md excepted.
# usage: scripts/build-pdfs.sh [course-folder ...]   (default: every cs* folder)
set -euo pipefail
cd "$(dirname "$0")/.."
courses=("$@"); [ ${#courses[@]} -gt 0 ] || courses=(cs*/)
fail=0
for c in "${courses[@]}"; do
  c=${c%/}
  for f in "$c"/*.md; do
    name=$(basename "$f" .md)
    [ "$name" = CREDITS ] && continue
    echo "$f"
    scripts/md2pdf.sh "$f" "$c/pdf/$name.pdf" .pdfbuild/img || { echo "FAILED: $f" >&2; fail=1; }
  done
done
exit $fail
