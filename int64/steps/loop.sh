# Take small jobs while the tree is warm: whenever int64/loop.env on this branch names a new ID,
# bring the scripts and patches up to date, run its STEPS, and push the logs to claude/int64-logs
# (a job's own log can only be read once the whole job has ended).
set +e +o pipefail   # a failed job is a result, not the end of the loop
R=https://github.com/${GITHUB_REPOSITORY}.git; C=/w/ctl
rm -rf $C /w/logrepo; git clone -q --depth 1 -b "$GITHUB_REF_NAME" $R $C
mkdir -p /w/logrepo; cd /w/logrepo; git init -q; git remote add o $R
last=
put() { cd /w/logrepo; git add -A; git commit -q -m "logs" || return 0
  git push -q -f o "$(git commit-tree HEAD^{tree} -m logs):refs/heads/$GITHUB_REF_NAME-logs" || true; }
while [ $(left) -gt 1500 ]; do
  cd $C; git fetch -q --depth 1 origin "$GITHUB_REF_NAME" && git reset -q --hard FETCH_HEAD || { sleep 20; continue; }
  id=$(sed -n 's/^ID=//p' int64/loop.env); steps=$(sed -n 's/^STEPS=//p' int64/loop.env | tr -d '"')
  if [ -z "$id" ] || [ "$id" = "$last" ]; then sleep 15; continue; fi
  last=$id; [ "$steps" = stop ] && break
  rm -rf /w/logrepo/*; echo "running $id: $steps" > /w/logrepo/STATUS; put
  for s in $steps; do
    t=$(date +%s)
    # A long step shows how far it is every minute and a half.
    ( while sleep 90; do tail -n 150 /w/logs/$s.log | cut -c1-600 > /w/logrepo/$s.log; put; done ) & watch=$!
    ( set -eo pipefail; HERE=$C/int64; source "$HERE/steps/$s.sh" ) > /w/logs/$s.log 2>&1; r=$?
    kill $watch 2>/dev/null; wait $watch 2>/dev/null
    echo "$s: $r ($(( $(date +%s) - t ))s, $(left)s left)" >> /w/logrepo/STATUS
    grep -E 'error:|FAILED:|undefined symbol|signature mismatch' /w/logs/$s.log | sort -u | head -3000 | cut -c1-600 > /w/logrepo/$s.errors
    tail -n 3000 /w/logs/$s.log | cut -c1-600 | tail -c 900000 > /w/logrepo/$s.log
    put; [ $r = 0 ] || break
  done
  echo "done $id" >> /w/logrepo/STATUS; put
done
