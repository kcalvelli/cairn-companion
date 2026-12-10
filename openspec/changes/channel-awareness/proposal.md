# Proposal: Channel Awareness

## Tier

Tier 1. The daemon tells the companion where a turn came from. The Tier 0 wrapper reads that context and does nothing when it's absent, so plain terminal use doesn't change.

## Why

The companion has no idea which channel it's on. Every channel tags its turns with a surface id and a trust tier, but the dispatcher uses those only for sessions, model choice and permissions. The model never sees them. The result, from the household XMPP room `xojabo` (anonymous trust):

- It took the room name for a "family word" and promised to remember it, on a surface where it can't write memory.
- It explained `dontAsk` mode, named `edge-companion-shell`, and told a room full of family to "allow the shell for this session".
- It could see the shell at all because spoke tools bypass the gateway. The anonymous deny list is built from the gateway's tool list, so spoke tools are never in it. Under `dontAsk` they're refused, but they're still offered to the model.

Separately, the Telegram adapter is dead weight. Its bot token leaked, the channel is already disabled in the fleet config, and nobody misses it.

## What Changes

- Each turn carries **channel context**: surface, trust tier, where it happened (DM, group room, guild channel, voice), who sent it when the channel knows, and whether the session is ephemeral.
- The dispatcher passes that context to the companion subprocess as environment variables. The wrapper adds a short, factual "current channel" block to the system prompt. Each surface gets its own guidance: voice is spoken aloud with no markdown, a group room has several readers, email gets written like email.
- On untrusted turns the block also says that tools are restricted, memory can't be saved from here, and refusals should be brief, with no plumbing and no suggestions to grant access.
- **Anonymous turns no longer load spoke MCP servers at all.** They don't show up in the tool list.
- **BREAKING:** the Telegram channel adapter is removed: the Rust module, the `teloxide` dependency, the `channels.telegram.*` home-manager options (now a removed-option error that names the replacement), the `COMPANION_MODEL_TELEGRAM` override, and the docs.

## Capabilities

### New Capabilities

- `channel-context`: the companion is told which channel, trust tier, place and sender a turn comes from, and gets guidance for that surface.
- `anonymous-tool-surface`: what tools an untrusted turn can see. This change covers spoke servers.

### Modified Capabilities

- `diagnostics`: the channel adapter state check no longer lists Telegram.

## Non-Goals

- **Memory writes from anonymous surfaces.** Anyone who can reach voice or the group room could plant notes that later load into owner sessions, which run with `bypassPermissions`. That's an injection path. Not doing it.
- **Outbound Discord DMs.** That's a separate feature with its own trust questions.
- **Speaker identification on voice.** Home Assistant doesn't tell us who's talking, and we won't guess.
- **Verifying sender identity.** Display names and MUC nicks are passed along labeled as unverified. Trust still comes only from the existing allowlists.
- **Changing any trust tier assignment.** No surface gains or loses tools, except that anonymous turns lose spoke tools they couldn't call anyway.

## Dependencies

Depends on the shipped changes `daemon-core`, `openai-gateway`, `channel-discord`, `channel-xmpp`, `channel-email`, `spoke-http-transport`, `model-overrides`, and `companion-doctor`.

## Impact

- `packages/companion-core`: `TurnRequest` gains a context field. Every channel and the D-Bus and gateway entry points fill it in. The dispatcher sets environment variables on the subprocess. Telegram module and dependency removed.
- `packages/companion/default.nix` (wrapper): appends the channel block and skips spoke config on anonymous turns.
- `modules/home-manager/default.nix`: Telegram options removed via `mkRemovedOptionModule`.
- `packages/cli-client`: test fixtures only.
- README, ROADMAP: Telegram removed, channel context documented.
- Fleet config: none needed. `channels.telegram` is already unset on every host.
