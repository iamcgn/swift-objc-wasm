# EasyCrypto through the coverage sweep as the workflow's sweep-int64 job runs it.
cd /w/web/swiftui-web; git fetch -q --depth 1 origin claude/int64; git reset -q --hard FETCH_HEAD
mkdir -p /w/sw; python3 -c "
import json; d=json.load(open('Tools/Coverage/corpus.json')); d['apps']=[a for a in d['apps'] if a.get('int64')]; json.dump(d, open('/w/sw/corpus.json','w')); print(d['apps'])"
export GITHUB_OUTPUT=/w/sw/out; : > $GITHUB_OUTPUT
python3 Tools/Coverage/sweep.py plan --corpus /w/sw/corpus.json --work /w/sw/corpus -o /w/sw/plan.json; cat $GITHUB_OUTPUT
python3 Tools/Coverage/sweep.py fetch --plan /w/sw/plan.json --work /w/sw/corpus --batch 0
python3 Tools/Coverage/sweep.py prepare --plan /w/sw/plan.json --work /w/sw/corpus --batch 0 --root "$PWD" --ios -o /w/sw/pkg
python3 Tools/Coverage/sweep.py run --plan /w/sw/plan.json --work /w/sw/corpus --pkg /w/sw/pkg --batch 0 --sdk swift-6.4.4-RELEASE_wasm-objc-int64 --show "" -o /w/sw/results-0.json | tail -40
python3 -c "
import json; r=json.load(open('/w/sw/results-0.json')); print(r['sdk'], r['deps'], [(a['name'], [(t.get('module'), t['status'], len(t['errors'])) for t in a['targets']]) for a in r['apps']])"
