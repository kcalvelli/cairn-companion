# Roadmap

cairn-companion is built in tiers. Each tier is a complete, shippable feature set that users can stop at if it meets their needs. Each OpenSpec change in `openspec/changes/` corresponds to one discrete piece of work that can be picked up independently, respecting the dependency ordering below.

This document is the master index. See individual `proposal.md` files for details.

## Current status

Tier 0, Tier 1, and Tier 2 are all live as of 2026-04-17. The project is in a stable state — feature work is slowing in favor of soak time, bug fixes, and follow-on polish.

- **Tier 0 (shell wrapper)** — shipped, in daily use.
- **Tier 1 (daemon + surfaces)** — daemon, OpenAI gateway, TUI dashboard, and three channel adapters (XMPP, email, Discord) are shipped. Telegram was removed 2026-12-10 after its bot token leaked. `cli-client` core subcommands are shipped; a handful of subcommands stay deferred by design.
- **Tier 2 (distributed agency)** — `spoke-tools`, `memory-tier`, and `spoke-http-transport` are shipped. Each machine runs its own gateway + spoke tools; memory syncs via Syncthing; remote spokes are HTTP MCP servers consumed directly. The original `distributed-routing` hub/spoke proposal is superseded and kept only for historical reference.

Open work: `cli-client` deferred subcommands, `tui-session-management`, `cairn-integration` (lives in the cairn repo). Nothing on this list is blocking — the project is shippable as-is. `companion-doctor` shipped 2026-06-10 (the first item from the post-v0.1 review queue in [IMPROVEMENTS.md](./IMPROVEMENTS.md)).

## Tiering philosophy

- **Tier 0** is the minimum viable product — a persona'd shell wrapper around Claude Code. Every cairn user gets this on day one.
- **Tier 1** adds a persistent user-level daemon that unlocks channel adapters (Discord/email/XMPP), an OpenAI-compatible HTTP gateway for voice and other non-interactive consumers (Home Assistant, etc.), a proper CLI, and a TUI dashboard. Users who want a "Sid is always there" experience on one machine stop here.
- **Tier 2** adds distributed agency — one companion identity that can act on whichever machine the user is currently using, via mcp-gateway over Tailscale. Users with multiple NixOS machines unlock this.

## The build order

Work proceeds roughly top-to-bottom. Items at the same level can be built in parallel once their dependencies are satisfied.

### Tier 0 — Foundation

- [x] **[bootstrap](./openspec/changes/archive/bootstrap/)** — Shell wrapper, home-manager module, minimal default persona files. Shipped 2026-04-05. Validated end-to-end on `edge` with a full production persona port (Sid Friday, five-file layout). `companion` binary, `lib.${system}.buildCompanion` helper, `homeManagerModules.default`, and character-free default persona are all live. *No dependencies.*

### Tier 1 — Daemon and local surfaces

- [x] **[daemon-core](./openspec/changes/archive/daemon-core/)** — User-level systemd daemon, D-Bus interface, session store. The foundation for every Tier 1+ feature. Shipped 2026-04-06. Validated end-to-end on `edge` — daemon starts via systemd, acquires D-Bus name, routes messages through `companion`, persists session mappings in SQLite, streams responses via signals. *Depends on: bootstrap*
- [x] **[openai-gateway](./openspec/changes/archive/openai-gateway/)** ⚠️ **REQUIRED FOR ZEROCLAW DECOMMISSION** — OpenAI-compatible `/v1/chat/completions` HTTP endpoint inside the daemon. Used by Home Assistant's Conversation integration as Sid's voice backend across every room. Shipped 2026-04-06. Gateway starts alongside D-Bus when enabled via `gateway.openai.enable = true`, serves streaming and non-streaming completions, configurable session policy, 32/32 tests passing. *Depends on: bootstrap, daemon-core*
- [~] **[cli-client](./openspec/changes/cli-client/)** — Rust CLI with subcommands, replacing the Tier 0 shell wrapper (while keeping backward compatibility). Core subcommands shipped 2026-04-07 (send, chat, status, sessions list, surfaces, stdin mode). Deferred: logs, session management, memory, shell completions. *Depends on: bootstrap, daemon-core*
- [x] **[tui-dashboard](./openspec/changes/archive/tui-dashboard/)** — Terminal-native dashboard built on ratatui. Shipped 2026-04-07. Sessions panel, live streaming conversation view, status bar, vim-style navigation, auto-reconnect. Deferred: memory/events/usage panels (need new daemon methods). *Depends on: bootstrap, daemon-core*
- [ ] **tui-session-management** — Session management in the TUI: list sessions by surface, view last activity, delete stale sessions. Motivated by a stale OpenAI gateway session that caused exit-1 failures after a model retirement — took 20 minutes of log diving to find what `sqlite3 sessions.db DELETE` would have fixed in 5 seconds. *Depends on: tui-dashboard, daemon-core*
- [x] ~~**[channel-telegram](./openspec/changes/archive/channel-telegram/)**~~ — **Removed 2026-12-10** in `channel-awareness`: the bot token leaked, someone pointed a webhook at it, and nobody used the channel. First channel adapter; establishes the pattern for subsequent adapters. Shipped 2026-04-07. teloxide long-poll, allowlist, edit-in-place streaming, 4096-char splitting, /new /status /help commands, typing indicator. Deployed on mini only (one bot token = one poller). *Depends on: bootstrap, daemon-core*
- [x] **[channel-email](./openspec/changes/archive/channel-email/)** — IMAP poll + SMTP adapter with thread preservation. Shipped 2026-04-10. async-imap polling + lettre SMTPS, thread-root threading via Message-ID/References, five-layer loop prevention, 32/32 tests passing, verified live on mini. *Depends on: bootstrap, daemon-core, channel-telegram (pattern reference)*
- [x] **[channel-discord](./openspec/changes/archive/channel-discord/)** — Discord bot adapter. Shipped 2026-04-16. serenity 0.12 gateway client, user-ID allowlist, edit-in-place streaming with 2000-char split, mention parsing for guild channels, `!new` / `!status` / `!help` bang commands, 142/142 tests passing, verified live on mini (Keith's `allowedUserIds`, mentionOnly=true, streamMode=single_message). Guild messages run at `TrustLevel::Anonymous` — room membership is not identity. Live test 8.4 (non-allowlisted DM → Anonymous) deferred; trust branching is unit-tested and exercised by guild-message path. *Depends on: bootstrap, daemon-core, channel-telegram (pattern reference)*
- [x] **[channel-awareness](./openspec/changes/archive/2026-12-10-channel-awareness/)** — The companion gets told which surface, trust tier, place and sender a turn came from: daemon-set `COMPANION_*` env vars, which the wrapper turns into a "current channel" block in the system prompt with per-surface guidance. Anonymous turns stop loading spoke servers. Telegram adapter removed. Shipped 2026-12-10, verified live on Discord. *Depends on: daemon-core, openai-gateway, channel-discord, channel-xmpp, channel-email, spoke-http-transport, model-overrides, companion-doctor.*
- [x] **[channel-xmpp](./openspec/changes/archive/channel-xmpp/)** — XMPP adapter for self-hosted servers. DM-feature-complete and shipped 2026-04-08. tokio-xmpp 5 + xmpp-parsers 0.22 with a custom `ServerConnector` that slots in our own rustls config (the upstream `StartTlsServerConnector` hardcodes its TLS config). Allowlisted DMs, bang commands (`!new` / `!status` / `!help`), reconnect-with-backoff verified live against a Prosody restart, deployed on mini against `chat.taile0fb4.ts.net` over Tailscale Serve TCP passthrough. **Phase 4 (XEP-0308 streaming corrections + XEP-0085 chat states)** and **Phase 5 (MUC join + loop trap + mention parsing)** are scoped as follow-up work in the archived change. *Depends on: bootstrap, daemon-core, channel-telegram (pattern reference)*
- [x] **[companion-doctor](./openspec/changes/archive/2026-06-10-companion-doctor/)** — `companion doctor` health check across every surface. Shipped 2026-06-10. Daemon liveness, session store, per-channel adapter state (new `GetHealth` D-Bus method + a `HealthRegistry` the adapters write to), gateway `/health`, every spoke in `spoke-servers.json`, workspace, and persona-file resolution, in one color-coded report with `--json`. Exits nonzero only on real `FAIL` — daemon-independent checks run even when the daemon is down, and session-scoped spokes (the `After=graphical-session.target` set) report `WARN` not `FAIL` when unreachable so a headless fleet host doesn't peg the exit code. 159 daemon + 10 CLI tests, verified live on edge + mini. *Depends on: daemon-core, cli-client.*
- [x] **[model-overrides](./openspec/changes/model-overrides/)** — Per-surface Claude model selection via Nix. Shipped 2026-05-28. `services.cairn-companion.daemon.defaultModel`, `channels.{email,discord,telegram,xmpp}.model`, and `gateway.openai.backendModel` lower to `COMPANION_MODEL_*` env vars; dispatcher resolves explicit-caller-override > per-surface > daemon-default > claude-code's own default before forming `--model` on the subprocess argv. Distinct from the cosmetic gateway `modelName` (the latter is what `/v1/models` echoes; the former is what actually runs). Zero behavior change when every option is left at `null`. *Depends on: daemon-core.*

**Tier 1 priority ordering:** `daemon-core` first (foundation), then `openai-gateway` immediately — it restores voice interaction that Sid users depend on today via HA Conversation, and its absence during migration would mean every voice satellite in the house stops working. `cli-client`, `tui-dashboard`, and `channel-telegram` can proceed in parallel after that. Remaining channels (`channel-email`, `channel-discord`, `channel-xmpp`) are new capabilities (not replacements) and can be scheduled based on desire, not urgency.

### Tier 2 — Distributed agency

- [x] **[spoke-tools](./openspec/changes/archive/spoke-tools/)** — MCP tool servers exposing local machine capabilities via mcp-gateway. Shipped 2026-04-16. Seven binaries in one cargo package (notify, screenshot, clipboard, journal, apps, niri, shell), hand-rolled JSON-RPC MCP stdio shell (no SDK crate), each registered as a `services.mcp-gateway.servers.companion-<tool>` via home-manager. Shell tool has allowlist-enforced execution with per-invocation audit logging to the user journal. Central-gateway caveat: all tools execute on whichever host runs mcp-gateway (edge in Keith's fleet), regardless of which host the caller sat at — distributed-routing is the fix when that becomes painful. Verified end-to-end on edge: notify fires, screenshot returns multimodal PNGs Sid describes accurately, clipboard round-trips, journal reads user units, apps launches URLs and .desktop entries, niri moves windows/workspaces, shell executes allowlisted commands with audit trail. *Depends on: bootstrap. Standalone-useful even without distributed-routing.*
- [x] **[memory-tier](./openspec/changes/archive/memory-tier/)** — Shared persistent memory across machines. Shipped 2026-04-17. Pins daemon-spawned Claude Code to workspace-as-cwd for stable project memory slug. Exposes memory read-only over D-Bus (list, read, index). CLI `companion memory list|show|index`. TUI memory panel (3/m to toggle). NixOS module for Syncthing-based cross-machine sync. Daemon regenerates MEMORY.md from frontmatter locally (`.stignore` prevents sync conflicts on the index). Verified bidirectional propagation between edge and mini — writes, deletes, and index updates all sync cleanly. *Depends on: bootstrap, daemon-core, cli-client, tui-dashboard.*
- [x] **[spoke-http-transport](./openspec/changes/archive/spoke-http-transport/)** — HTTP transport mode for spoke tools, enabling remote spokes across the fleet. Shipped 2026-04-17. Spokes bypass mcp-gateway entirely — the module generates `spoke-servers.json` with local HTTP spokes at localhost + fleet peer spokes at Tailscale addresses, passed to Claude Code as a direct `--mcp-config`. Fleet config option (`services.cairn-companion.fleet`) auto-generates the spoke config from a `peers` attrset — no hand-written per-host entries. Session-dependent HTTP services (notify, screenshot, clipboard, apps, niri) start `After=graphical-session.target` for Wayland env access. Verified bidirectional: edge→mini and mini→edge, including launching browsers and sending notifications across hosts from Telegram. *Depends on: spoke-tools.*
- [~] **[distributed-routing](./openspec/changes/distributed-routing/)** — Superseded by spoke-http-transport + shared memory. The original hub/spoke routing proposal assumed a centralized hub that proxied tool calls. The actual solution is simpler: each machine runs its own gateway + spoke tools, memory syncs via Syncthing, and remote tools are HTTP MCP servers the gateway connects to directly. Kept for historical reference. *Depends on: bootstrap, daemon-core, spoke-tools, cli-client*

### Consumer-side (lives in cairn repo, not this one)

- [ ] **[cairn-integration](./openspec/changes/cairn-integration/)** — Thin cairn-side wiring that imports this flake and exposes cairn-friendly defaults. *Depends on: bootstrap (at minimum). The actual change artifact will live in cairn/openspec/changes/, not here.*

## How to pick the next proposal

When you're ready to implement something:

1. Check `ROADMAP.md` (this file) for the current status of each proposal
2. Pick any proposal whose dependencies are all marked complete
3. Open that proposal's directory (`openspec/changes/<name>/`)
4. Read `proposal.md` to understand the motivation, scope, and success criteria
5. If the proposal is still a skeleton, flesh out `specs/` and `tasks.md` before writing any code
6. Implement against `tasks.md`, checking items off as they complete
7. Once all tasks are done and success criteria are met, archive the change to `openspec/changes/archive/<name>/` and update this ROADMAP

## Key non-negotiables (enforced in `openspec/config.yaml`)

Every proposal must honor these rules:

- **Wrapper around claude-code only.** If Claude Code already does it, we don't reimplement it.
- **No separate auth layer.** User's existing claude-code credentials + Tailscale network trust are the only auth mechanisms.
- **Per-user home-manager for runtime.** System-level NixOS modules only for infrastructure concerns (e.g., Syncthing sync) that cannot live in user scope.
- **Character-free default persona.** Personality is opt-in via user-supplied files.
- **Tier discipline.** Proposals declare their tier and don't depend on tiers above themselves.

## Estimated total scope

- **Tier 0 alone**: ~200 lines of Nix + shell + two markdown files. Shippable in a single sitting.
- **Tier 1 complete**: ~3,500 LoC Rust + ~350 lines of Nix. Multiple proposals, weeks of work if pursued sequentially. (Increased from original estimate to account for the `openai-gateway` HTTP server component.)
- **Tier 2 complete**: +1,500 LoC Rust (mostly tool servers and hub routing) + ~200 lines of Nix.
Total under 5,000 LoC Rust and ~800 LoC Nix for the entire project — an order of magnitude smaller than comparable agent frameworks, because we delegate everything Claude Code already does.
