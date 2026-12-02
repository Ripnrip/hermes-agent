## 2026-12-01 — The Desktop That Finally Showed Up

### The tale
We went looking for the quiet queue, and ended up spinning the whole stack: telemetry, dashboards, a fresh desktop build, and a running Electron that actually loaded.

### What we accomplished
- Raised the midnight Qdrant/gateway health-check timeout (5s → 8s) and confirmed the daily cron gate: gateway healthy, Qdrant healthy, Slack AsyncApp fix present, desktop noise fix present, 6 hermes LaunchAgents loaded.
- Verified the vector home `secondbrain_learnings`: 215 points, status green, 14 MB, one of six live collections.
- Audited Hermes/Claude/Codex plugins, LaunchAgents, cron/night jobs, and hooks for silent re-arm and loop-blocking footguns — found 7 cron jobs silently failing (Heartbeat 22×, loose-ends-nag 32×, Cloak 11×, HTTP 404; Loose Ends PDF 3×, Morning briefing 2×, HTTP 429), all delivered `local` with zero alert path.
- Authored open-source hygiene skill at `~/.agents/skills/hygiene/SKILL.md` capturing verified patterns (knowledge-search guards, LaunchAgent KeepAlive/successfulExit, cron delivery channels, hook matchers, localStorage pickers, footguns).
- Proved telemetry working: Phoenix OTLP backend live at `127.0.0.1:6006`; shared metrics SQLite (`telemetry/shared_metrics/metrics.sqlite3`) populated with 2,014 counter_aggregates, 55 telemetry_state, 13 package_outbox — counters for model routes, tool calls, task runs, engagement, friction, loop guards, update runs.
- Verified all dashboards: Phoenix `200`, gateway `/health` `200`, desktop dev server `200`, Electron renderer running.
- Built and ran the desktop app: `pnpm run build` ✓ (Node 26 via `/Users/admin/.hermes/tools/node-26.12.1-darwin-arm64/bin`), Vite dev server on `127.0.0.1:5174` ✓, Electron launched and loaded ✓.
- Completed context-driver audit — changelog prose + SQLite JSON blobs + hook/plist reads + bash outputs were the top consumers; no pruning needed (append-only protected).

### TODO carried forward
- Unwrap the 404 model failures behind the quiet job failures (Heartbeat, loose-ends-nag, Cloak patrol) and restore delivery.
- Open upstream PRs for cron eligibility bug (`session_closeout_capture.py:44-46`) and desktop backend fix.

### Reflection
A local delivery channel makes a failing job a quiet funeral; a desktop that won't build is just a very patient sculpture.


## 2026-12-01 — The Queue That Kept Filing Its Own Quiet

### The tale
We went looking for the source of the last quiet outage, and found a queue that filed its own paperwork — and then burned it unread.

### What we accomplished
- Raised the midnight Qdrant/gateway health-check timeout (5s → 8s) and confirmed the daily cron gate: gateway healthy, Qdrant healthy, Slack AsyncApp fix present, desktop noise fix present, 6 hermes LaunchAgents loaded.
- Verified the vector home `secondbrain_learnings`: 215 points, status green, 14 MB, one of six live collections.
- Audited Hermes/Claude/Codex plugins, LaunchAgents, cron/night jobs, and hooks for silent re-arm and loop-blocking footguns.

### TODO carried forward
- Unwrap the 404 model failures behind the quiet job failures (Heartbeat, loose-ends-nag, Cloak patrol) and restore delivery.
- Author the open-source hygiene skill from the verified patterns; record audit findings.

### Reflection
A local delivery channel makes a failing job a quiet funeral.


## 2026-11-17 — A disconnect in a trenchcoat

### The tale
A pasted log snippet showed an ordinary client disconnect dressed up as a full `ERROR`
traceback. Turned out `starlette`'s `WebSocketDisconnected` isn't a subclass of
`WebSocketDisconnect` in this fork's pinned version — the receive loop only caught the latter,
so the former fell through to the generic handler and panicked over nothing.

### What we accomplished
- Added the missing import and except branch in `tui_gateway/ws.py`, matching the existing
  clean-disconnect branch's handling exactly.
- Wrote a regression test that asserts the real observable difference — the logged `reason=`
  value and absence of an `ERROR` record — after catching that a first-draft version asserting
  only session cleanup passed identically whether the bug was fixed or not.
- Confirmed the test fails without the fix (`reason=receive_failed` + traceback) and passes
  with it; full file 17/17.
- Committed (`9a2c1a3f6b`) and pushed to `fork/fix/ws-disconnected-exception-handling` — `origin`
  (NousResearch) is read-only for this identity. Tracked as HAB-1560.

### TODO carried forward
- PR not opened yet (GitHub offered the link; wasn't asked for).

### Reflection
Two exceptions with near-identical names and identical real-world meaning can sit in
completely unrelated class hierarchies. Check the MRO before trusting an `except` clause to
cover a similarly-named sibling — and check that a test actually distinguishes fixed from
broken before trusting it either.


## 2026-11-17 — The gateway brought vinyl; the API missed its cue

### The tale
We followed the stall from a noisy terminal launch into the actual application bundle, separated signing from backend readiness, and gave Hermes a home in Applications. A native log companion took the side stage. The next Skills timeout reminded us that a health-check encore is no substitute for the real set.

### What we accomplished
- Installed and verified Developer ID-signed Hermes, retaining a rollback bundle; repeat installation leaves identical content unchanged.
- Built a reusable Swift desktop-handoff skill and shareable archive, with a cached native menu-bar log viewer.
- Fixed terminal renderer-listener disposal and opened upstream PR #156801; 17 targeted tests passed with TypeScript/lint checks.
- Recorded the journey, current incident evidence and Andromeda operational handoff.

### TODO carried forward
- Resolve recurring 30-second Skills/toolsets and 5-second model-info timeouts under HAB-1552, coordinated with HAB-1550.
- Prove fresh chat, resume, sustained responsiveness, Spotlight search and native viewer menu behavior.
- Await upstream maintainer workflow approval and review. Restore Linear authorization before claiming a BIN cross-link.

### Reflection
A signed app can start beautifully while its service drops the beat. Keep packaging, route responsiveness and real user flows as separate proofs.


# Changelog

## 2026-10-22 — "The Flake We Never Ate" (and a changelog back from the dead)

### The tale

Light day in this repo, by design: the source tree never moved. Everything that actually broke today lived one directory up, in `~/.claude`, and it is journaled in full over in multibrain. Two things belong here, though, because they are about *this* checkout.

First, the noise. Every `cd` into the repo printed two `nix: command not found` lines, and two is the whole clue — `direnv stdlib` shows `use_flake` making exactly two `nix` calls, `print-dev-env` then `profile wipe-history`. There is no nix on this machine: nothing on PATH, no `/nix`, no default profile. The repo ships `flake.nix` for contributors who live in Nix; this install resolves through the installer's venv closure instead, selected per-version by `install-stamp.json`. So `use flake` fails, `eval` of empty output exports nothing, direnv falls through to the normal shell, and the whole install keeps working while the complaint keeps printing. Cosmetic, and `direnv deny` ends it losslessly — `.envrc` holds nothing but `watch_file` lines and that one `use flake`. Worth writing down mainly so nobody installs Nix hoping to fix a gateway or Desktop problem; those resolve through the venv and would never see a Nix shell.

Second, a recovery. The `Changelog.md` from the 21st — the "B-side of the same single" entry — vanished when `scripts/install.sh` autostashed the working tree on its way to `main`. It was never lost, just filed somewhere non-obvious: because the file had been `git add`ed before the install ran, it rode in the stash's **index** parent, `stash@{0}^2`, not the untracked parent `^3` where you would reasonably look first for a file that is untracked *now*. One `git show 'stash@{0}^2:Changelog.md'` and it was back, intact at 55 lines, with today's entry going on top of it rather than replacing it.

### What we accomplished

- Diagnosed the `nix: command not found` pair as direnv `use_flake` with no nix installed — cosmetic; confirmed the install runs from the venv closure, not the flake.
- Recovered `Changelog.md` from `stash@{0}^2` (the staged-index parent) after the installer autostash swallowed it; restored with history intact.
- Confirmed `hermes gateway run` **is** the production mode — the launchd job runs exactly `hermes gateway run --external-supervisor`, and the only verbosity knobs are `-v`/`-vv`, neither of which the plist passes. There is no debug/prod split to switch to.

### TODO carried forward

- `hermes_cli/web_server_dashboard.py` :869/:952 — `_get_dashboard_plugins()` and `in_process_router_refused()` still run synchronously on the event loop upstream, while the very next line `to_thread`s a disk scan. Still the one genuine open contribution; still not filed.
- HAB-1120 never pushed. The local `session_controls.py` fix (commit `40a42ad770b`) stays deliberately orphaned — upstream's batched `session_live_listing.py` supersedes it.
- `stash@{0}` (`hermes-install-autostash-20261022-035857`) still holds the desktop electron work and `tools/skill_manager_tool.py` symlink work, unapplied.
- Two API keys still exposed in `~/Library/LaunchAgents/com.binarybros.codex-remote-control.plist` — rotate and move to Keychain.
- `direnv deny` not yet run; the two-line greeting is still there by choice.

### Reflection

A quiet entry in a repo is still worth writing when the quiet is the finding. Two of today's three symptoms in this checkout turned out to be "working as intended, loudly" — the flake noise, and `hermes gateway` which I was asked to replace with "a prod version" that does not exist because it is already the prod version. The instinct to go hunting for a more efficient mode was reasonable and completely inverted; what felt like a debug build was last week's event-loop flapping, already fixed by riding upstream main.

The stash lesson is the durable one. `--include-untracked` splits your work across two different parents depending on whether you had staged it, and the intuitive guess is wrong exactly when the file is untracked today but was staged then. Check all parents before concluding something is gone.

## 2026-10-21 — "B-side of the same single" (the gateway plays the dashboard's old hit)

### The tale
Began as a complaint with a hypothesis attached: Desktop connects, works a few minutes, hangs, can't find the backend — and surely some always-on Hermes serving Slack and Telegram is fighting the one Desktop wants, so shouldn't there just be *one* gateway?

There is one gateway. That was the whole trick of it. `ai.hermes.gateway` under launchd serves Slack, Telegram, Desktop, the TUI and the dashboard out of a single asyncio process, and Desktop is explicitly coded to route *through* it rather than spawn its own backend (`apps/desktop/electron/main.ts:10784`, "#88296"). The instinct was already the architecture. What the instinct missed is that one shared loop is also one shared throat to grab.

Two wrong turns before the right one, both worth admitting. The `id_token` in `auth.json` had expired five days back — looked damning, meant nothing, because `access_token` is the one that authorizes and it was good through the 25th. Then PID 47920, squatting on the dashboard's :9119 in uninterruptible wait with a command line made of a thousand characters of inline python, read like a corpse; it was the healthy dashboard, mid-`readdir`, wearing Hermes's normal bootstrap wrapper. Both hypotheses died on contact with `ps` run twice.

The actual witness was sitting in the log the entire time. `gateway.shutdown_watchdog` doesn't die quietly — when the event loop misses three liveness probes it dumps *every thread's stack* and exits 75 so launchd will bring it back. The `[hermes]` thread's frames pointed straight through `tui_gateway/ws.py` dispatch into `session_controls.py:537 list_sessions` → `closed_and_unviewed` → `local_receipt`, and there it was: one synchronous SQLite read, per live session, inline on the loop. A Desktop pane asking "what sessions do I have?" froze the process that was also holding Slack and Telegram. Watchdog fires, launchd restarts, works for a few minutes, next listing, again. `runs = 219`.

And the punchline, three days late: this is the B-side of the entry directly below. October 18 un-wedged the dashboard's uvicorn loop from a blocking `os.scandir` and carried forward a TODO to audit other sync disk calls in async handlers. That audit's answer was sitting uncommitted in the working tree the whole time — the `web_server_dashboard.py` offloads from that session had never been committed — and the same hazard had meanwhile grown a second head one directory over, in `gateway/`, where the stakes are every surface at once instead of one dead port.

### What we accomplished
- Root-caused the exit-75 flapping from the watchdog's own thread dump: `session.list` ran one `db.get_session` + `local_receipt` SQLite read per live session, inline on the shared event loop.
- Fixed `session.list` (`gateway/session_controls.py`): `authorize()` stays on the loop — safe because it's pure in-memory for a live session, its storage-reading recovery branch only firing for a session *absent* from `authority.sessions` — and the per-session reads collapse into one `await asyncio.to_thread(...)` hop, with a staleness re-check for a row evicted during the await.
- Committed the matching, previously-uncommitted work: `session_active_list.py` (sibling verb) and `web_server_dashboard.py` (the Oct 18 dashboard offloads, finally landed).
- Added a regression test that can only pass while the loop still turns: the threaded read blocks on a `loop.call_soon_threadsafe` callback. Proved red/green — fix stashed → "session.list blocked the gateway event loop"; restored → green.
- 45 passed across the broader listing suite; `ruff` clean on all five files; committed as `40a42ad770b` (HAB-1120) with lefthook's python lint passing.
- Restarted the gateway gracefully (12s drain). One PID held 21+ minutes through the window where it had been dying hourly; zero watchdog stalls since.
- Ruled out and documented three red herrings so nobody re-chases them: the stale `id_token`, the "wedged" dashboard PID, and two 0-byte unheld update `.lock` sidecars whose companion marker and pause record were both absent.

### TODO carried forward
- **Push and upstream this** — the commit is local only, on a checkout the live gateway runs from. Upstream is read-only; it goes via the `Ripnrip/hermes-agent` fork.
- Generalize the Oct 18 TODO rather than call it done: the rule is no blocking filesystem *or SQLite* work on an event loop anywhere in `gateway/` **or** `hermes_cli/` — not just route handlers. Any verb looping over sessions and touching storage per item is a suspect.
- `OSError: [Errno 22]` from aiohttp's `SO_KEEPALIVE` on Python 3.14 — recurring in `gateway.error.log`, smells like a genuine 3.14/aiohttp incompatibility, deserves its own ticket.
- Telegram IPv4 connect failures and sticky-path re-walking, also recurring, also untouched here.
- `tests/home_io_guard.py` trips on the real `~/.hermes/manifest.json` for tests using the heavier `_authority`/`_create` fixtures, because this checkout lives *inside* the real HERMES_HOME. Pre-existing; it makes parts of the suite unrunnable locally.
- Still uncommitted as separate concerns: `apps/desktop/electron/{main,renderer-heap-flags,zoom}.ts` (+tests) and `tools/skill_manager_tool.py` (+test).

### Reflection
The hypothesis was right about the shape of the system and wrong about the shape of the failure, which is the most expensive kind of almost-right. "There should be one gateway" was already true; the bug was that one gateway means one event loop, and an event loop is a resource you can starve with something as innocent as a list view. Correlated multi-surface outages aren't evidence of a conflict between clients — they're evidence of a shared thread.

The other lesson is cheaper and more embarrassing: the answer was already written down, twice. The watchdog had been dumping the exact blocking frame into the log for three days, and the fix for the sibling case was sitting in the working tree uncommitted. Both were skipped in favor of theories. Read the dump first; `git status` is also a changelog.

## 2026-10-18 — "The event loop that couldn't" (Hermes dashboard :9119 un-wedged)

### The tale
`http://127.0.0.1:9119/models` — and every other endpoint on the Hermes dashboard — hung: TCP connect succeeded, then silence. Port 9119 is the dashboard web server (default `hermes dashboard` port), not a model API. A process sample of the wedged PID (94463) showed the asyncio event-loop main thread stuck in a synchronous `os.scandir` directory walk → `readdir` → `__getdirentries64`, inside `_plugin_api_request_refused` and `in_process_router_refused` in `hermes_cli/web_server_dashboard.py`. Because uvicorn/FastAPI run every HTTP handler on the single event-loop thread, one blocking filesystem call stole the thread from all of them.

### What we accomplished
- Root-caused via `sample 94463`: main thread blocked on `os_scandir` → `readdir` → `__getdirentries64` in the dashboard process.
- Offloaded both disk-reading call sites to worker threads via `await asyncio.to_thread(...)`:
  - `_plugin_api_request_refused` → `_get_dashboard_plugins()` (web_server_dashboard.py:869)
  - `forward` dependency → `in_process_router_refused()` (web_server_dashboard.py:952)
- Killed the wedged PID, freed :9119, restarted `hermes dashboard --no-open --host 127.0.0.1 --port 9119`.
- Verified: `GET /models` → HTTP 200 (~9ms); `GET /api/status` → HTTP 200 (~1.2s).

### TODO carried forward
- Audit other synchronous `os.scandir`/`os.listdir`/`Path.iterdir`/`os.walk` calls invoked from async route handlers or dependencies in `hermes_cli/` and offload them to a threadpool.

### Reflection
Blocking filesystem I/O on the event loop is a classic, silent wedge — it doesn't error, it just stops answering. `asyncio.to_thread` is the right seam here because these are pure disk reads with no context dependency.

### Audit addendum (2026-12-01)
- Hygiene skill: `~/.agents/skills/hygiene/SKILL.md`.
- Failing jobs: Heartbeat (22x, 404), loose-ends-nag (32x, 404), Cloak Router Health (11x, 404), Evening Recap (1x), Loose Ends PDF (3x, 429), Morning briefing (2x, 429), muse-nightly-review (1x).
- Footguns: broad Codex hook matchers (`.*`), plur guard on every tool call; KeepAlive=true on qdrant-mcp-server; local-only cron delivery.
- Upstream PRs: NousResearch/hermes-agent (origin), Ripnrip/hermes-agent (fork); latest commit 637e2ec7f5.
