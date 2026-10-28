#!/bin/bash
# Build the audit harness: the probes in this directory plus the app's own
# engines. The engines are copied rather than imported because the probes read
# members the app keeps private, and they are copied into a build directory so
# this one stays just the probes.
#
#     tools/audit/sync.sh            # builds /tmp/trace-audit/judge
#     HIPWHY=1 /tmp/trace-audit/judge katie0674
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../../Climbing App/Analysis"
OUT="${1:-/tmp/trace-audit}"
mkdir -p "$OUT"
cp "$HERE"/*.swift "$OUT"/
for f in "$SRC"/*.swift; do
  b=$(basename "$f")
  [ "$b" = "Upright.swift" ] && continue
  [ "$b" = "ClimbAnalyzer.swift" ] && continue
  sed -E "s/(^|[[:space:]])private[[:space:]]+/\\1/g" "$f" > "$OUT/$b"
done
cd "$OUT" && swiftc -O -parse-as-library *.swift -o judge 2>&1 | grep -E "error:" | head -20 || true
echo "built $OUT/judge"
