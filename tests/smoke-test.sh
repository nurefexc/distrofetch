#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# Filesystem-based integration test: local HTTP server + mock drivers.
# Run: ./tests/smoke-test.sh

set -uo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
CLI="$ROOT/distrofetch"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/distrofetch-test.XXXXXX")
SERVER_PID=""
KEEP=${KEEP_TEST_DIR:-0}

fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "ok - $*"; }

cleanup() {
  if [[ -n $SERVER_PID ]] && kill -0 "$SERVER_PID" 2>/dev/null; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  if [[ $KEEP == 1 ]]; then
    echo "Test directory kept: $TMP" >&2
  else
    rm -rf -- "$TMP"
  fi
}
trap cleanup EXIT

for cmd in jq curl python3 sha256sum dd flock; do
  command -v "$cmd" >/dev/null 2>&1 || fail "missing dependency: $cmd"
done

mkdir -p -- "$TMP/serve" "$TMP/drivers" "$TMP/lib" "$TMP/cache" \
              "$TMP/runtime" "$TMP/lockrt" \
              "$TMP/dest1" "$TMP/dest2" "$TMP/override"

# --- Mock driver: returns the fields supplied in params JSON ---
cat >"$TMP/drivers/mock.sh" <<'EOF'
#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
set -uo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"
[[ ${1:-} == check ]] || { echo "only check is supported" >&2; exit 2; }
p=${2:-'{}'}
jq -n \
  --arg version "$(jq -r '.version // ""' <<<"$p")" \
  --arg filename "$(jq -r '.filename // ""' <<<"$p")" \
  --arg url "$(jq -r '.url // ""' <<<"$p")" \
  --arg sha256 "$(jq -r '.sha256 // ""' <<<"$p")" \
  '{version:$version, filename:$filename, url:$url, sha256:$sha256}'
EOF
cp -- "$ROOT/lib/common.sh" "$TMP/lib/common.sh"
chmod +x -- "$TMP/drivers/mock.sh"

# --- Test ISOs and local HTTP server ---
for f in good-v1.iso skip-v1.iso; do
  dd if=/dev/urandom of="$TMP/serve/$f" bs=1M count=2 status=none || fail "cannot create $f"
done
GOOD_SHA=$(sha256sum "$TMP/serve/good-v1.iso" | awk '{print $1}')
SKIP_SHA=$(sha256sum "$TMP/serve/skip-v1.iso" | awk '{print $1}')
cp -- "$TMP/serve/skip-v1.iso" "$TMP/dest2/skip-v1.iso"

PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$TMP/serve" >"$TMP/http.log" 2>&1 &
SERVER_PID=$!
BASE="http://127.0.0.1:$PORT"

# One broken URL, one broken checksum, one good target with two destinations,
# and one target that is already installed.
jq -n \
  --arg base "$BASE" --arg goodsha "$GOOD_SHA" --arg skipsha "$SKIP_SHA" \
  --arg mock "$TMP/drivers/mock.sh" \
  --arg d1 "$TMP/dest1" --arg d2 "$TMP/dest2" --arg def "$TMP/dest1" \
  '{
    destinations: {default: $def, check_writable: true},
    settings: {keep_previous_version: false, min_free_space_mb: 0},
    targets: [
      {id:"test-badurl",name:"Bad URL",driver:$mock,params:{version:"1",filename:"nope.iso",url:($base + "/nope.iso"),sha256:$goodsha},enabled:true,destinations:[$d1]},
      {id:"test-badsha",name:"Bad SHA",driver:$mock,params:{version:"1",filename:"badsha-v1.iso",url:($base + "/good-v1.iso"),sha256:"0000000000000000000000000000000000000000000000000000000000000000"},enabled:true,destinations:[$d1]},
      {id:"test-good",name:"Good ISO",driver:$mock,params:{version:"1",filename:"good-v1.iso",url:($base + "/good-v1.iso"),sha256:$goodsha},enabled:true,destinations:[$d1, ($d2 + "/{filename}")]},
      {id:"test-skip",name:"Skip ISO",driver:$mock,params:{version:"1",filename:"skip-v1.iso",url:($base + "/skip-v1.iso"),sha256:$skipsha},enabled:true,destinations:[$d2]}
    ]
  }' >"$TMP/config.json"

jq -n --arg sha "$SKIP_SHA" --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  '{installed:{"test-skip":{version:"1",filename:"skip-v1.iso",sha256:$sha,updated_at:$now}}}' \
  >"$TMP/state.json"

COMMON=("$CLI" --config "$TMP/config.json" --state "$TMP/state.json" --cache-dir "$TMP/cache" --runtime-dir "$TMP/runtime")

# --- 1. Full run ---
set +e
"${COMMON[@]}" >"$TMP/run.log" 2>&1
rc=$?
set -e
[[ $rc -eq 2 ]] || fail "expected exit code 2 on partial failure, got $rc"
grep -q "Finished with" "$TMP/run.log" || fail "missing final log line"
grep -q "continuing" "$TMP/run.log" || fail "run did not continue after failures"
ok "full run with error tolerance"

# --- 2. State and files ---
[[ $(jq -r '.installed["test-good"].version // empty' "$TMP/state.json") == 1 ]] || fail "good item missing from state"
[[ -z $(jq -r '.installed["test-badurl"] // empty' "$TMP/state.json") ]] || fail "bad URL item entered state"
[[ -z $(jq -r '.installed["test-badsha"] // empty' "$TMP/state.json") ]] || fail "bad checksum item entered state"
[[ -f "$TMP/dest1/good-v1.iso" ]] || fail "good ISO missing from first destination"
[[ -f "$TMP/dest2/good-v1.iso" ]] || fail "good ISO missing from second destination ({filename} expansion)"
[[ ! -e "$TMP/dest1/badsha-v1.iso" ]] || fail "bad-checksum ISO reached a destination"
[[ $(sha256sum "$TMP/dest1/good-v1.iso" | awk '{print $1}') == "$GOOD_SHA" ]] || fail "copied ISO checksum mismatch"
[[ ! -e "$TMP/cache/good-v1.iso" ]] || fail "cache was not cleaned"
ok "state, checksum, multi-destination copy, cache cleanup"

# --- 2b. status and verify commands ---
"${COMMON[@]}" status >"$TMP/status.txt" 2>&1 || fail "status failed"
grep -q "test-good" "$TMP/status.txt" || fail "status missing target id"
"${COMMON[@]}" status --json >"$TMP/status.json" 2>&1 || fail "status --json failed"
jq -e 'length == 4' "$TMP/status.json" >/dev/null || fail "status --json bad length"
"${COMMON[@]}" verify --json >"$TMP/verify.json" 2>&1 || true
jq -e 'all(.[]; .status == "ok" or .status == "missing-state" or .status == "missing-file")' "$TMP/verify.json" >/dev/null || fail "verify did not report expected statuses"
jq -e 'any(.[]; .id == "test-good" and .status == "ok")' "$TMP/verify.json" >/dev/null || fail "verify did not confirm good item"
ok "status and verify commands"

# --- 3. progress.json and query modes ---
jq -e '.running == false and .overall.total_items == 4 and .last_error != null' "$TMP/runtime/progress.json" >/dev/null || fail "progress.json is not finalized"
[[ -z $("${COMMON[@]}" --progress --short) ]] || fail "--short must be empty when idle"
"$CLI" --runtime-dir "$TMP/runtime" --progress --json | jq -e '.running == false' >/dev/null || fail "--progress --json failed"
jq -n '{running:true,pid:42,started_at:"2026-11-18T12:00:00Z",overall:{current_index:2,total_items:8,percent:18},current_item:{id:"manjaro-kde",name:"Manjaro KDE",phase:"downloading",percent:45,bytes_downloaded:1,bytes_total:2},last_error:null}' \
  >"$TMP/lockrt/progress.json"
SHORT=$("$CLI" --runtime-dir "$TMP/lockrt" --progress --short)
[[ $SHORT == 'ISO 2/8 [Manjaro KDE: 45% downloading]' ]] || fail "unexpected --short output: $SHORT"
ok "progress queries (human/json/short)"

# --- 4. --dest override copies a missing destination ---
jq -n --arg base "$BASE" --arg goodsha "$GOOD_SHA" --arg mock "$TMP/drivers/mock.sh" --arg def "$TMP/dest1" \
  '{destinations:{default:$def},settings:{keep_previous_version:false,min_free_space_mb:0},targets:[{id:"test-good",name:"Good ISO",driver:$mock,params:{version:"1",filename:"good-v1.iso",url:($base + "/good-v1.iso"),sha256:$goodsha},enabled:true,destinations:["/unused/default"]}]}' \
  >"$TMP/override-config.json"
"$CLI" --config "$TMP/override-config.json" --state "$TMP/state.json" \
  --cache-dir "$TMP/cache" --runtime-dir "$TMP/runtime" --dest "$TMP/override" \
  >"$TMP/override.log" 2>&1 || fail "--dest run failed"
[[ -f "$TMP/override/good-v1.iso" ]] || fail "--dest override did not create the file"
ok "--dest override"

# --- 5. Dry-run does not write state ---
cp -- "$TMP/state.json" "$TMP/state.before.json"
"${COMMON[@]}" --dry-run >"$TMP/dry.log" 2>&1 || fail "dry-run failed"
cmp -s "$TMP/state.json" "$TMP/state.before.json" || fail "dry-run modified state"
grep -q "DRY-RUN" "$TMP/dry.log" || fail "dry-run log line missing"
ok "dry-run"

# --- 6. --only selects a single target ---
"${COMMON[@]}" --only test-good --dry-run >"$TMP/only.log" 2>&1 || fail "--only run failed"
grep -q "Good ISO" "$TMP/only.log" || fail "--only did not select the requested target"
if grep -q "Bad URL" "$TMP/only.log"; then
  fail "--only processed an unrequested target"
fi
ok "--only target selection"

# --- 7. Single instance (flock) ---
( exec 9>"$TMP/lockrt/lock"; flock 9; sleep 4 ) & LOCKER=$!
sleep 0.3
set +e
"$CLI" --runtime-dir "$TMP/lockrt" --config "$TMP/config.json" --state "$TMP/state.json" \
  --cache-dir "$TMP/cache" >"$TMP/lock.log" 2>&1
LOCK_RC=$?
set -e
kill "$LOCKER" 2>/dev/null || true
wait "$LOCKER" 2>/dev/null || true
[[ $LOCK_RC == 1 ]] || fail "second instance did not exit with 1 (rc=$LOCK_RC)"
grep -q "already running" "$TMP/lock.log" || fail "missing lock error message"
ok "flock single instance"

# --- 8. check-config detects errors ---
jq -n --arg mock "$TMP/drivers/mock.sh" '{destinations:{default:"/tmp"},targets:[{id:"dup",name:"A",driver:$mock,enabled:true,params:{}},{id:"dup",name:"B",driver:$mock,enabled:true,params:{}}]}' >"$TMP/bad-config.json"
set +e
"$CLI" --config "$TMP/bad-config.json" check-config >"$TMP/checkcfg.log" 2>&1
rc=$?
set -e
[[ $rc -eq 1 ]] || fail "check-config should fail on duplicate id (rc=$rc)"
grep -q "duplicate target id" "$TMP/checkcfg.log" || fail "check-config missing duplicate message"
"$CLI" --config "$TMP/config.json" check-config >"$TMP/checkcfg-ok.log" 2>&1 || fail "check-config failed on valid config"
ok "check-config"

# --- 9. SHA-512 checksum and keep_cache=true ---
mkdir -p "$TMP/isos"
cp -- "$TMP/dest1/good-v1.iso" "$TMP/isos/good-v1.iso"
GOOD_SHA512=$(sha512sum "$TMP/isos/good-v1.iso" | awk '{print $1}')
mkdir -p "$TMP/dest-sha512"
jq -n --arg base "$BASE" --arg goodsha "$GOOD_SHA512" --arg mock "$TMP/drivers/mock.sh" --arg def "$TMP/dest-sha512" \
  '{destinations:{default:$def},settings:{keep_previous_version:false,min_free_space_mb:0,keep_cache:true},targets:[{id:"test-sha512",name:"SHA512 ISO",driver:$mock,params:{version:"1",filename:"good-v1.iso",url:($base + "/good-v1.iso"),sha256:$goodsha},enabled:true}]}' \
  >"$TMP/sha512-config.json"
"$CLI" --config "$TMP/sha512-config.json" --state "$TMP/sha512-state.json" \
  --cache-dir "$TMP/sha512-cache" --runtime-dir "$TMP/runtime" >"$TMP/sha512.log" 2>&1 || fail "sha512 run failed"
[[ -f "$TMP/dest-sha512/good-v1.iso" ]] || fail "sha512 run did not copy file"
[[ -f "$TMP/sha512-cache/good-v1.iso" ]] || fail "keep_cache=true should preserve cache"
ok "sha512 and keep_cache"

# --- 10. signature policy warn/require with fake gpg ---
FAKEBIN="$TMP/fakebin"
mkdir -p "$FAKEBIN"
cat >"$FAKEBIN/gpg" <<'FAKE'
#!/usr/bin/env bash
exit 0
FAKE
cat >"$FAKEBIN/gpgv" <<'FAKE'
#!/usr/bin/env bash
exit 0
FAKE
chmod +x "$FAKEBIN/gpg" "$FAKEBIN/gpgv"

# mock driver that includes checksum signature metadata
cat >"$TMP/drivers/mock-sig.sh" <<'DRV'
#!/usr/bin/env bash
set -euo pipefail
[[ ${1:-} == check ]] || exit 2
params=${2:-'{}'}
jq -n --argjson p "$params" '{version:$p.version,filename:$p.filename,url:$p.url,sha256:$p.sha256,checksum_file_url:$p.checksum_file_url,checksum_sig_url:$p.checksum_sig_url,sig_type:"checksum-file-detached"}'
DRV
chmod +x "$TMP/drivers/mock-sig.sh"

jq -n --arg base "$BASE" --arg goodsha "$GOOD_SHA" --arg mock "$TMP/drivers/mock-sig.sh" --arg def "$TMP/dest-sig" \
  '{destinations:{default:$def},settings:{keep_previous_version:false,min_free_space_mb:0},targets:[{id:"sig-good",name:"Sig ISO",driver:$mock,params:{version:"1",filename:"good-v1.iso",url:($base + "/good-v1.iso"),sha256:$goodsha,checksum_file_url:($base + "/good-v1.iso.sha256"),checksum_sig_url:($base + "/good-v1.iso.sha256.sig")},enabled:true}]}' \
  >"$TMP/sig-config.json"

# serve fake checksum/sig files
printf '%s  %s\n' "$GOOD_SHA" "good-v1.iso" >"$TMP/isos/good-v1.iso.sha256"
printf 'fake-signature\n' >"$TMP/isos/good-v1.iso.sha256.sig"
python3 -m http.server --bind 127.0.0.1 0 --directory "$TMP/isos" >"$TMP/http2.log" 2>&1 & SRV2=$!
sleep 0.3
PORT2=$(ss -ltnp | grep "pid=$SRV2," | awk '{print $4}' | tail -n1 | sed 's/.*://')
BASE2="http://127.0.0.1:$PORT2"
jq -n --arg base "$BASE2" --arg goodsha "$GOOD_SHA" --arg mock "$TMP/drivers/mock-sig.sh" --arg def "$TMP/dest-sig" \
  '{destinations:{default:$def},settings:{keep_previous_version:false,min_free_space_mb:0},targets:[{id:"sig-good",name:"Sig ISO",driver:$mock,params:{version:"1",filename:"good-v1.iso",url:($base + "/good-v1.iso"),sha256:$goodsha,checksum_file_url:($base + "/good-v1.iso.sha256"),checksum_sig_url:($base + "/good-v1.iso.sha256.sig")},enabled:true}]}' \
  >"$TMP/sig-config.json"
BASE="$BASE2" 

PATH="$FAKEBIN:$PATH" "$CLI" --config "$TMP/sig-config.json" --state "$TMP/sig-state.json" \
  --cache-dir "$TMP/sig-cache" --runtime-dir "$TMP/runtime" --dry-run --verify-signature=require \
  >"$TMP/sig-ok.log" 2>&1 || fail "signature require with fake gpg should pass"
grep -q "verifying checksum signature" "$TMP/sig-ok.log" || fail "missing signature verification log"

# failing gpg + warn should continue
cat >"$FAKEBIN/gpg" <<'FAKE'
#!/usr/bin/env bash
exit 1
FAKE
cat >"$FAKEBIN/gpgv" <<'FAKE'
#!/usr/bin/env bash
exit 1
FAKE
chmod +x "$FAKEBIN/gpg" "$FAKEBIN/gpgv"

PATH="$FAKEBIN:$PATH" "$CLI" --config "$TMP/sig-config.json" --state "$TMP/sig-state.json" \
  --cache-dir "$TMP/sig-cache" --runtime-dir "$TMP/runtime" --dry-run --verify-signature=warn \
  >"$TMP/sig-warn.log" 2>&1 || fail "signature warn should not fail run"
grep -q "signature verification warning" "$TMP/sig-warn.log" || fail "missing signature warning"

# failing gpg + require should fail
set +e
PATH="$FAKEBIN:$PATH" "$CLI" --config "$TMP/sig-config.json" --state "$TMP/sig-state.json" \
  --cache-dir "$TMP/sig-cache" --runtime-dir "$TMP/runtime" --dry-run --verify-signature=require \
  >"$TMP/sig-req.log" 2>&1
rc=$?
set -e
[[ $rc -eq 2 ]] || fail "signature require should fail with exit 2 (rc=$rc)"
ok "signature policy warn/require"

echo "ALL TESTS PASSED"
