#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
mount --bind "$p" /tmp/quimby-12803917
p=/tmp/quimby-12803917
cd "$root"
. build/quimby-flight-08/gate-env.sh
prior="$root/build-cache/proof-layout/product/build-cache/proof-layout"
export FLIGHT_HX_ROOT="$prior/Flight-hx" FLIGHT_WEB_PACKAGE="$prior/Flight-hx"
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
export TMPDIR="$p/tmp" LIBGL_ALWAYS_SOFTWARE=1 XDG_SESSION_TYPE=x11
cd "$p/product"
xvfb-run -a bash -s -- "$p" <<'RUN'
set -eu
p=$1
printf 'Run\tBuild exit\tCheck exit\tResult\n' > "$p/render-results.tsv"
for number in {1..5}; do
 out="$p/render-$number/PublicAlternateRenderEventWebSmoke"
 build=0
 check=
 node host/scripts/build-flight-app.mjs web "$FLIGHT_WEB_PACKAGE" test/flight-app PublicAlternateRenderEventWebSmoke "$out" > "$p/logs/render-$number-build.log" 2>&1 || build=$?
 result=BUILD_FAILURE
 if [[ $build == 0 ]]; then
  check=0
  node test/flight-app/check-web.mjs "$out" --public-render-event > "$p/logs/render-$number-check.log" 2>&1 || check=$?
  if [[ $check == 0 ]]; then result=PASS; else result=FAIL; fi
 fi
 printf '%s\t%s\t%s\t%s\n' "$number" "$build" "$check" "$result" >> "$p/render-results.tsv"
done
RUN
