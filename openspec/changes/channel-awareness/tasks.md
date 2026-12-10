# Tasks

## 1. Remove the Telegram adapter

- [x] 1.1 Delete `packages/companion-core/src/channels/telegram/`, its `mod` line, the startup and shutdown wiring in `main.rs`, and the `teloxide` dependency. Verify `cargo build` and `cargo test` pass in `packages/companion-core`.
- [x] 1.2 Drop the `telegram` field and env var from `ModelConfig` and fix its tests. Verify `cargo test model_config` passes.
- [x] 1.3 Replace the `channels.telegram` options and env lowering in `modules/home-manager/default.nix` with `lib.mkRemovedOptionModule`. Verify the fleet config still evaluates: `nix eval` of edge's and mini's home-manager activation against this checkout.
- [x] 1.4 Strip Telegram from README, ROADMAP, the doc comments in `channels/mod.rs` and `channels/util.rs`, and the `doctor`/`health` test fixtures. Verify `grep -ri telegram` outside `openspec/changes/archive` and this change only turns up arbitrary test surface strings.

## 2. Channel context in the daemon

- [x] 2.1 Add `ChannelContext { place, sender, ephemeral }` with `Default` and a `clean()` helper (no control characters or newlines, 80-char cap) to `dispatcher.rs`, and add `context` to `TurnRequest`. Verify unit tests for newline stripping, truncation at a char boundary, and empty input.
- [x] 2.2 Set `COMPANION_SURFACE`, `COMPANION_TRUST`, `COMPANION_PLACE`, `COMPANION_SENDER` and `COMPANION_EPHEMERAL` on the subprocess. Add an `env` mode to `mock_companion.sh` and a dispatcher test that checks the variables come through sanitized, for both owner and anonymous turns.
- [x] 2.3 Fill in context at every `TurnRequest` site: Discord DM and guild, XMPP DM and MUC, email, the gateway (ephemeral derived from session policy), and D-Bus (default). Verify `cargo build` and `cargo test` pass.

- [x] 2.4 Start every message with a `[channel: …]` header, because `--resume` keeps the original system prompt (verified live on mini, claude-code 2.1.340). Verify with `header_carries_current_turn_context` and `prompt_body_is_prefixed_with_channel_header`.

## 3. Wrapper

- [x] 3.1 In `packages/companion/default.nix`, append a `## Current channel` block to `$PERSONA` when `COMPANION_SURFACE` is set: surface, trust, unverified place and sender, per-surface guidance, the ephemeral line, and the anonymous-trust line. No character voice. Verify by building the wrapper and running it with a fake `claude` that prints its args: the block is there with the variables set and absent without them.
- [x] 3.2 Skip `--mcp-config=$SPOKE_CONFIG` unless `COMPANION_TRUST` is unset or `owner`. Verify with the same fake-`claude` harness for `owner`, `anonymous` and unset.
- [x] 3.3 Document channel context and the anonymous spoke rule in README's channel section. Verify the section reads correctly.

## 4. Integration

- [x] 4.1 Run `cargo test` and `cargo clippy` for companion-core and cli-client, and `openspec validate channel-awareness --strict`. Tests and validation green, and clippy reports nothing new (its existing warnings are older than this change).

## Workflow follow-up

- Deploy to mini and edge (`nixos-rebuild switch --flake .#<host>` in nixos_config after bumping the input). This needs Keith's go-ahead.
- Live check: ask Sid in xojabo what channel he's on. Ask voice the same.
- Archive the change once it's verified live.
