#!/usr/bin/env bash
# The steps of the 64-bit Int build (see .github/workflows/int64-build.yml). STEPS names them.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
export S=/w/src; mkdir -p $S /w/logs /w/out
deadline=$(( $(date +%s) + ${MINUTES:-290} * 60 ))
left() { echo $(( deadline - $(date +%s) )); }
if ls /w/in/*.tar.zst* >/dev/null 2>&1; then
  cat /w/in/*.tar.zst* | zstd -dc -T0 | tar -x -C /w && rm -rf /w/in
  df -h /w | tail -1
fi
git config --global --add safe.directory '*'
git config --global user.email ci@localhost; git config --global user.name ci
if [ -n "${GH_TOKEN:-}" ]; then git config --global http.https://github.com/.extraheader "AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)"; fi
rc=0
for step in $STEPS; do
  echo "::group::$step ($(left)s left)"
  ( set -eo pipefail; source "$HERE/steps/$step.sh" ) 2>&1 | tee /w/logs/$step.log | tail -c 60000 | tail -n 400
  rc=${PIPESTATUS[0]}
  echo "::endgroup::"
  echo "== $step: $rc ($(left)s left)"
  [ "$rc" = 0 ] || { grep -n -E 'error:|FAILED:|undefined symbol' /w/logs/$step.log | head -60; break; }
done
if [ -n "${SAVE:-}" ]; then
  df -h /w | tail -1; du -sh $S/build/*/* 2>/dev/null | sort -h | tail -15
  rm -rf /w/out/*; tar -C /w -c src | zstd -T0 -3 | split -b 1900m - /w/out/tree.tar.zst.
  ls -la /w/out
fi
exit $rc
