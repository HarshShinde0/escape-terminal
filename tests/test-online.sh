#!/usr/bin/env bash
# tests/test-online.sh - client integration test against an in-memory mock HTTP API

set -u

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export APP_DIR

PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$1"; }

if ! command -v node >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  printf 'Skipping online tests (node or curl missing).\n'
  exit 0
fi

PORT="$((18000 + RANDOM % 10000))"
API_URL="http://127.0.0.1:${PORT}"
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY
export no_proxy="127.0.0.1,localhost"
export NO_PROXY="127.0.0.1,localhost"
SERVER_LOG="$(mktemp "${TMPDIR:-/tmp}/escape-mock.XXXXXX")"
MOCK_SCRIPT="$(mktemp "${TMPDIR:-/tmp}/escape-mock-js.XXXXXX.mjs")"
STATE_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/escape-online-state.XXXXXX")"

cat > "$MOCK_SCRIPT" <<'MOCKJS'
import http from "node:http";
import crypto from "node:crypto";

const port = Number(process.env.PORT || "8787");
const accounts = new Map();
const tokens = new Map();
const runs = new Map();
const parties = new Map();
let nextRunId = 1;

const b64 = (s) => Buffer.from(s, "utf8").toString("base64");
const LEVELS = {
  "1_1": {
    roomName: "Mock Wing 1",
    title: "Mock Stream",
    story: "Read mock stream.",
    hint: "cat key.txt",
    done: "Mock 1.1 done.",
    answer: "MOCK-1001",
    files: [`FILE|key.txt|644|${b64("DOOR CODE: MOCK-1001\n")}`],
    locks: [],
  },
  "1_2": {
    roomName: "Mock Wing 1",
    title: "Locked Payload",
    story: "Unlock and decode .vault/secret.b64.",
    hint: "chmod +r .vault/secret.b64 && cat .vault/secret.b64 | base64 -d",
    done: "Mock 1.2 done.",
    answer: "MOCK-2002",
    files: [`FILE|.vault/secret.b64|644|${b64(b64("CODE=MOCK-2002\n"))}`],
    locks: ["LOCK|read|.vault/secret.b64"],
  },
  "2_1": {
    roomName: "Mock Wing 2",
    title: "Gate Script",
    story: "Run gate.sh.",
    hint: "chmod +x gate.sh && ./gate.sh",
    done: "Mock 2.1 done.",
    answer: "MOCK-3003",
    files: [`FILE|gate.sh|644|${b64("#!/bin/sh\necho GATE_KEY=MOCK-3003\n")}`],
    locks: ["LOCK|exec|gate.sh"],
  },
  "2_2": {
    roomName: "Mock Wing 2",
    title: "Final Relay",
    story: "Read final.txt.",
    hint: "cat final.txt",
    done: "Mock 2.2 done.",
    answer: "MOCK-4004",
    files: [`FILE|final.txt|644|${b64("FINAL=MOCK-4004\n")}`],
    locks: [],
  },
};

function parseKv(text) {
  const out = {};
  for (const line of text.split(/\r?\n/)) {
    if (!line) continue;
    const eq = line.indexOf("=");
    if (eq <= 0) continue;
    const k = line.slice(0, eq).trim();
    out[k] = k === "password" ? line.slice(eq + 1) : line.slice(eq + 1).trim();
  }
  return out;
}

function send(res, status, body) {
  const txt = body.endsWith("\n") ? body : `${body}\n`;
  res.writeHead(status, { "Content-Type": "text/plain; charset=utf-8" });
  res.end(txt);
}

function auth(req) {
  const h = req.headers.authorization || "";
  if (!h.startsWith("Bearer ")) return null;
  return tokens.get(h.slice(7).trim()) || null;
}

function newToken(handle, isGuest = false) {
  const tok = `et_${crypto.randomBytes(16).toString("hex")}`;
  tokens.set(tok, { handle, isGuest });
  return tok;
}

http.createServer(async (req, res) => {
  const chunks = [];
  for await (const c of req) chunks.push(c);
  const kv = parseKv(Buffer.concat(chunks).toString("utf8"));
  const u = new URL(req.url || "/", `http://127.0.0.1:${port}`);
  const p = u.pathname;

  if (req.method === "GET" && p === "/api/v1/health") {
    return send(res, 200, "OK=1\nVERSION=1.0.0");
  }
  if (req.method === "POST" && p === "/api/v1/register") {
    if (!kv.password || kv.password.length < 8) return send(res, 400, "OK=0\nERROR=Password must be 8 characters or more.");
    if (accounts.has(kv.handle)) return send(res, 409, "OK=0\nERROR=Handle is already taken.");
    accounts.set(kv.handle, kv.password);
    return send(res, 200, `OK=1\nHANDLE=${kv.handle}\nTOKEN=${newToken(kv.handle)}`);
  }
  if (req.method === "POST" && p === "/api/v1/login") {
    if (accounts.get(kv.handle) !== kv.password) return send(res, 401, "OK=0\nERROR=Invalid handle or password.");
    return send(res, 200, `OK=1\nHANDLE=${kv.handle}\nTOKEN=${newToken(kv.handle)}`);
  }
  if (req.method === "POST" && p === "/api/v1/logout") {
    const h = (req.headers.authorization || "").slice(7).trim();
    tokens.delete(h);
    return send(res, 200, "OK=1");
  }
  if (req.method === "POST" && p === "/api/v1/run/start") {
    const user = auth(req);
    if (!user) return send(res, 401, "OK=0\nERROR=Authentication required.");
    if (user.isGuest) return send(res, 403, "OK=0\nERROR=Guests cannot start public runs.");
    const id = nextRunId++;
    const pack = kv.kind === "public_ctf" ? "ctf" : "campaign";
    runs.set(id, { id, handle: user.handle, pack, room: 1, level: 1, solved: 0, hints: 0, finished: false, partyCode: null });
    return send(res, 200, `OK=1\nRUN_ID=${id}\nPACK=${pack}\nTOTAL_ROOMS=2\nTOTAL_LEVELS=4`);
  }
  if (req.method === "POST" && p === "/api/v1/party/create") {
    const user = auth(req);
    if (!user || user.isGuest) return send(res, 401, "OK=0\nERROR=Auth required.");
    const code = `CELL-${crypto.randomBytes(2).toString("hex").toUpperCase()}`;
    const id = nextRunId++;
    const run = { id, handle: user.handle, pack: kv.pack || "ctf", mode: kv.mode || "race", room: 1, level: 1, solved: 0, hints: 0, finished: false, partyCode: code };
    runs.set(id, run);
    parties.set(code, { code, pack: run.pack, mode: run.mode, members: [run] });
    return send(res, 200, `OK=1\nPARTY_CODE=${code}\nRUN_ID=${id}\nPACK=${run.pack}\nMODE=${run.mode}\nTOTAL_ROOMS=2\nTOTAL_LEVELS=4`);
  }
  if (req.method === "POST" && p === "/api/v1/party/join") {
    const party = parties.get(kv.code);
    if (!party) return send(res, 404, "OK=0\nERROR=Party not found.");
    if (party.members.length >= 5) return send(res, 403, "OK=0\nERROR=Party is full (5/5 players).");
    const tok = newToken(kv.handle, true);
    const id = nextRunId++;
    const lead = party.members[0];
    const run = { id, handle: kv.handle, pack: party.pack, mode: party.mode, room: lead.room, level: lead.level, solved: lead.solved, hints: 0, finished: false, partyCode: party.code };
    runs.set(id, run);
    party.members.push(run);
    return send(res, 200, `OK=1\nPARTY_CODE=${party.code}\nHANDLE=${kv.handle}\nRUN_ID=${id}\nPACK=${party.pack}\nMODE=${party.mode}\nTOTAL_ROOMS=2\nTOTAL_LEVELS=4\nTOKEN=${tok}`);
  }
  if (req.method === "GET" && p === "/api/v1/run/level") {
    const user = auth(req);
    const run = runs.get(Number(u.searchParams.get("run_id") || "0"));
    if (!user || !run) return send(res, 404, "OK=0\nERROR=Run not found.");
    if (run.finished) return send(res, 200, "OK=1\nFINISHED=1");
    const lvl = LEVELS[`${run.room}_${run.level}`];
    return send(res, 200, [
      "OK=1", "FINISHED=0", `ROOM=${run.room}`, `LEVEL=${run.level}`,
      `ROOM_NAME=${lvl.roomName}`, "ROOM_INTRO=Mock intro.", "ROOM_DONE=Mock room cleared.",
      "LEVEL_COUNT=2", "TOTAL_ROOMS=2", "TOTAL_LEVELS=4",
      `SOLVED=${run.solved}`, `HINT_COUNT=${run.hints}`, "ELAPSED=1",
      `TITLE=${lvl.title}`, `STORY=${lvl.story}`, `DONE=${lvl.done}`,
      ...lvl.files, ...lvl.locks,
    ].join("\n"));
  }
  if (req.method === "POST" && p === "/api/v1/run/hint") {
    const run = runs.get(Number(kv.run_id || "0"));
    if (!run) return send(res, 404, "OK=0\nERROR=Run not found.");
    run.hints += 1;
    const lvl = LEVELS[`${run.room}_${run.level}`];
    return send(res, 200, `OK=1\nHINT=${lvl.hint}\nHINT_COUNT=${run.hints}`);
  }
  if (req.method === "POST" && p === "/api/v1/verify") {
    const run = runs.get(Number(kv.run_id || "0"));
    if (!run) return send(res, 404, "OK=0\nERROR=Run not found.");
    const lvl = LEVELS[`${run.room}_${run.level}`];
    if ((kv.code || "").trim().toUpperCase() !== lvl.answer) return send(res, 200, "OK=0");
    run.solved += 1;
    if (run.level < 2) { run.level += 1; }
    else if (run.room < 2) { run.room += 1; run.level = 1; }
    else { run.finished = true; }
    if (run.partyCode && run.mode === "coop") {
      for (const m of parties.get(run.partyCode).members) {
        m.room = run.room; m.level = run.level; m.solved = run.solved; m.finished = run.finished;
      }
    }
    return send(res, 200, `OK=1\nSOLVED=${run.solved}\nFINISHED=${run.finished ? 1 : 0}\nNEXT_ROOM=${run.room}\nNEXT_LEVEL=${run.level}`);
  }
  if (req.method === "GET" && p.startsWith("/api/v1/party/")) {
    const party = parties.get(p.slice("/api/v1/party/".length));
    if (!party) return send(res, 404, "OK=0\nERROR=Party not found.");
    const lines = ["OK=1", `MODE=${party.mode}`, `PACK=${party.pack}`, `COUNT=${party.members.length}`, "MAX_PLAYERS=5", "TOTAL_LEVELS=4"];
    for (const m of party.members) lines.push(`PLAYER|${m.handle}|${m.room}|${m.level}|${m.solved}|${m.hints}|5|${m.finished ? 1 : 0}`);
    return send(res, 200, lines.join("\n"));
  }
  if (req.method === "GET" && p === "/api/v1/leaderboard") {
    const scope = u.searchParams.get("scope") || "global";
    const list = Array.from(runs.values()).filter((r) => !r.partyCode && r.solved > 0);
    const lines = ["OK=1", `SCOPE=${scope}`];
    list.forEach((r, idx) => lines.push(`BOARD|${idx + 1}|${r.handle}|${r.solved}|${r.hints}|10|A|${r.pack}`));
    return send(res, 200, lines.join("\n"));
  }
  send(res, 404, "OK=0\nERROR=Not found.");
}).listen(port, "127.0.0.1", () => console.log("READY"));
MOCKJS

PORT="$PORT" node "$MOCK_SCRIPT" >"$SERVER_LOG" 2>&1 &
SRV_PID=$!

cleanup_online() {
  kill "$SRV_PID" 2>/dev/null || true
  wait "$SRV_PID" 2>/dev/null || true
  rm -rf "$STATE_ROOT" "$SERVER_LOG" "$MOCK_SCRIPT"
}
trap cleanup_online EXIT

ready=0
for _ in $(seq 1 50); do
  if ! kill -0 "$SRV_PID" 2>/dev/null; then
    break
  fi
  if curl -sf "${API_URL}/api/v1/health" | grep -q "OK=1"; then
    ready=1
    break
  fi
  sleep 0.2
done

if [ "$ready" -eq 1 ]; then
  pass
else
  fail "mock API server failed to start (node $(node --version 2>&1))"
  cat "$SERVER_LOG"
  exit 1
fi

# 1. Registration (handle + password), login, logout, and auth checks
H1_STATE="$STATE_ROOT/p1"
mkdir -p "$H1_STATE"

short_out="$(ESCAPE_PASSWORD=short XDG_STATE_HOME="$STATE_ROOT/short" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --register bob 2>&1 || true)"
if [[ "$short_out" == *"8 characters"* ]]; then pass; else fail "short password should fail: $short_out"; fi

reg_out="$(ESCAPE_PASSWORD='strong=pass!99' XDG_STATE_HOME="$H1_STATE" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --register alice 2>&1)"
if [[ "$reg_out" == *"Registered and logged in as alice"* ]]; then pass; else fail "registration failed: $reg_out"; fi
if [ -f "$H1_STATE/escape-terminal/auth" ]; then pass; else fail "auth file missing"; fi

dup_out="$(ESCAPE_PASSWORD='strong=pass!99' XDG_STATE_HOME="$STATE_ROOT/dup" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --register alice 2>&1 || true)"
if [[ "$dup_out" == *"already taken"* ]]; then pass; else fail "duplicate handle should fail: $dup_out"; fi

bad_login="$(ESCAPE_PASSWORD='wrongpass123' XDG_STATE_HOME="$STATE_ROOT/badlogin" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --login alice 2>&1 || true)"
if [[ "$bad_login" == *"Invalid handle or password"* ]]; then pass; else fail "wrong password should fail: $bad_login"; fi

OLD_TOK="$(awk -F= '/^TOKEN=/{print $2}' "$H1_STATE/escape-terminal/auth")"
logout_out="$(XDG_STATE_HOME="$H1_STATE" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --logout 2>&1)"
if [[ "$logout_out" == *"Logged out"* ]] && [ ! -e "$H1_STATE/escape-terminal/auth" ]; then pass; else fail "logout failed: $logout_out"; fi

revoked_code="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $OLD_TOK" -X POST -d 'kind=public_ctf' "${API_URL}/api/v1/run/start")"
if [ "$revoked_code" = "401" ]; then pass; else fail "revoked token should get 401, got $revoked_code"; fi

login_out="$(ESCAPE_PASSWORD='strong=pass!99' XDG_STATE_HOME="$H1_STATE" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --login alice 2>&1)"
if [[ "$login_out" == *"Logged in as alice"* ]] && [ -f "$H1_STATE/escape-terminal/auth" ]; then pass; else fail "login failed: $login_out"; fi

# 2. Client CTF flow: FILE delivery, LOCK|read, LOCK|exec, wrong guess, hint, completion
read_until_prompt() {
  local fd="$1" chunk="" acc=""
  while IFS= read -r -d '>' chunk <&"$fd"; do
    acc+="${chunk}>"
    case "$acc" in
      *bash\>* | *bash:*\> )
        printf '%s' "$acc"
        return 0
        ;;
    esac
  done
  printf '%s' "$acc"
  return 1
}

solve_mock_level() {
  local r="$1" l="$2" fd_in="$3" fd_out="$4" resp="" c=""
  case "${r}_${l}" in
    1_1)
      printf 'cat key.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -oE 'MOCK-[0-9]+' | head -n 1)"
      ;;
    1_2)
      printf 'chmod +r .vault/secret.b64\n' >&"$fd_in"
      read_until_prompt "$fd_out" >/dev/null
      printf 'cat .vault/secret.b64 | base64 -d\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -oE 'MOCK-[0-9]+' | head -n 1)"
      ;;
    2_1)
      printf 'chmod +x gate.sh\n' >&"$fd_in"
      read_until_prompt "$fd_out" >/dev/null
      printf './gate.sh\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -oE 'MOCK-[0-9]+' | head -n 1)"
      ;;
    2_2)
      printf 'cat final.txt\n' >&"$fd_in"
      resp="$(read_until_prompt "$fd_out")"
      c="$(printf '%s\n' "$resp" | grep -oE 'MOCK-[0-9]+' | head -n 1)"
      ;;
  esac
  printf '%s' "$c" | tr -d '\r\n '
}

coproc CTF_GAME { XDG_STATE_HOME="$H1_STATE" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --ctf 2>&1; }
read_until_prompt "${CTF_GAME[0]}" >/dev/null

printf 'unlock WRONG\n' >&"${CTF_GAME[1]}"
wrong_resp="$(read_until_prompt "${CTF_GAME[0]}")"
if [[ "$wrong_resp" == *"Wrong code"* ]]; then pass; else fail "client did not handle wrong code"; fi

printf 'hint\n' >&"${CTF_GAME[1]}"
hint_resp="$(read_until_prompt "${CTF_GAME[0]}")"
if [[ "$hint_resp" == *"Hint:"* ]]; then pass; else fail "hint failed"; fi

CTF_OUT=""
for pair in "1 1" "1 2" "2 1" "2 2"; do
  r="${pair% *}"
  l="${pair#* }"
  c="$(solve_mock_level "$r" "$l" "${CTF_GAME[1]}" "${CTF_GAME[0]}")"
  if [ -z "$c" ]; then
    fail "could not extract code at R${r}L${l}"
    printf 'quit\n' >&"${CTF_GAME[1]}"
    break
  fi
  printf 'unlock %s\n' "$c" >&"${CTF_GAME[1]}"
  if [ "$r" = "2" ] && [ "$l" = "2" ]; then
    CTF_OUT="$(cat <&"${CTF_GAME[0]}")"
  else
    read_until_prompt "${CTF_GAME[0]}" >/dev/null
  fi
done
wait "${CTF_GAME_PID:-}" 2>/dev/null || true

if [[ "$CTF_OUT" == *"YOU ESCAPED"* && "$CTF_OUT" == *"4/4"* ]]; then
  pass
else
  fail "CTF playthrough failed: $CTF_OUT"
fi

# 3. 5-player party cap, co-op sync, guest 403 block, and leaderboards
TOKEN1="$(awk -F= '/^TOKEN=/{print $2}' "$H1_STATE/escape-terminal/auth")"
party_resp="$(curl -sf -X POST -H "Authorization: Bearer $TOKEN1" --data-binary $'pack=ctf\nmode=coop' "${API_URL}/api/v1/party/create")"
PCODE="$(printf '%s\n' "$party_resp" | awk -F= '/^PARTY_CODE=/{print $2}')"
if [ -n "$PCODE" ]; then pass; else fail "party create failed: $party_resp"; fi

for idx in 2 3 4 5; do
  jresp="$(curl -sf -X POST --data-binary "code=${PCODE}"$'\n'"handle=friend${idx}" "${API_URL}/api/v1/party/join")"
  if [[ "$jresp" == *"OK=1"* ]]; then pass; else fail "friend${idx} join failed: $jresp"; fi
done

full_code="$(curl -s -o /dev/null -w '%{http_code}' -X POST --data-binary "code=${PCODE}"$'\n'"handle=friend6" "${API_URL}/api/v1/party/join")"
if [ "$full_code" = "403" ]; then pass; else fail "6th player should get 403, got $full_code"; fi

pstat="$(curl -sf -H "Authorization: Bearer $TOKEN1" "${API_URL}/api/v1/party/${PCODE}")"
if [[ "$pstat" == *"COUNT=5"* && "$pstat" == *"friend5"* ]]; then pass; else fail "party status mismatch: $pstat"; fi

RUN1="$(printf '%s\n' "$party_resp" | awk -F= '/^RUN_ID=/{print $2}')"
vresp="$(curl -sf -X POST -H "Authorization: Bearer $TOKEN1" --data-binary "run_id=${RUN1}"$'\n'"code=MOCK-1001" "${API_URL}/api/v1/verify")"
if [[ "$vresp" == *"OK=1"* && "$vresp" == *"NEXT_LEVEL=2"* ]]; then pass; else fail "coop verify failed: $vresp"; fi
pstat2="$(curl -sf -H "Authorization: Bearer $TOKEN1" "${API_URL}/api/v1/party/${PCODE}")"
if [[ "$pstat2" == *"PLAYER|friend2|1|2|1|"* ]]; then pass; else fail "coop did not sync friend2: $pstat2"; fi

GUEST_TOK="$(printf '%s\n' "$jresp" | awk -F= '/^TOKEN=/{print $2}')"
guest_code="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $GUEST_TOK" -X POST -d 'kind=public_ctf' "${API_URL}/api/v1/run/start")"
if [ "$guest_code" = "403" ]; then pass; else fail "guest should get 403 on public_ctf, got $guest_code"; fi

lb_ctf="$(XDG_STATE_HOME="$H1_STATE" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --leaderboard ctf 2>&1)"
if [[ "$lb_ctf" == *"alice"* && "$lb_ctf" == *"4"* ]]; then pass; else fail "CTF leaderboard missing alice: $lb_ctf"; fi

lb_me="$(XDG_STATE_HOME="$H1_STATE" bash "$APP_DIR/escape-terminal" --plain --api "$API_URL" --leaderboard me 2>&1)"
if [[ "$lb_me" == *"alice"* ]]; then pass; else fail "personal leaderboard missing alice: $lb_me"; fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
