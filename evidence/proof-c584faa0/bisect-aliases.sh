#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$p/../.." && pwd)
parcel="$repo/../handoff/in/received/review-3c6d8093"
cd "$repo"
. build/quimby-flight-08/gate-env.sh
prior="$repo/build-cache/proof-layout/product/build-cache/proof-layout"
export TMPDIR="$p/tmp" npm_config_cache="$prior/npm-cache" npm_config_offline=true
export CHROMIUM="$p/product/test/harness/chromium-flight.sh" CHROMIUM_BINARY=/tmp/integration-chromium
cd "$p/bisect-product"
for item in baseline:1b88c548 0052:e9bac62b 0053:1c14647a 0054:cdf7e3e0; do
 step=${item%%:*}
 label=${item#*:}
 if [[ $step != baseline ]]; then
  git apply --index "$parcel"/commits/"$step"-*.patch
  git -c user.name=Integration -c user.email=integration@local commit -qm "Apply reviewed change $label"
 fi
 git rev-parse 'HEAD^{tree}' > "$p/logs/$label-tree.txt"
 package="$p/bisect-package-$label"
 for task in npm swc aliases; do
  code=0
  case "$task" in
   npm) node scripts/npm/build.mjs "$prior/Flight-hx" /tmp/integration-openfl-npm/reference "$package" > "$p/logs/$label-$task.log" 2>&1 || code=$? ;;
   swc) node scripts/npm/build-swc.mjs "$package" > "$p/logs/$label-$task.log" 2>&1 || code=$? ;;
   aliases) xvfb-run -a node scripts/npm/check-royale.mjs "$package" --flash-aliases > "$p/logs/$label-$task.log" 2>&1 || code=$? ;;
  esac
  printf '%s\n' "$code" > "$p/logs/$label-$task.exit"
  test "$code" = 0 || exit "$code"
 done
done
