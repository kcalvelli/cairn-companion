# Design

## Context

Every channel builds a `TurnRequest { surface_id, conversation_id, message_text, trust, model }` and hands it to the dispatcher. The dispatcher runs `companion` (the Tier 0 wrapper) with stream-json flags, a trust-dependent `--permission-mode`, and, for anonymous turns, a `--settings` deny/allow JSON. The wrapper composes the persona into one `--append-system-prompt`, adds `--mcp-config` for the gateway, and adds a second `--mcp-config` for `spoke-servers.json` if that file exists, regardless of trust.

The anonymous deny list is built from `mcp-gw --json list`. Spokes are direct HTTP servers that aren't registered with the gateway, so their tools are never denied. Under `dontAsk` they're refused at call time, but the model still sees them.

## Goals / Non-Goals

**Goals:**
- One mechanism, set by the daemon and read by the wrapper, that works for every surface, including surfaces added later.
- Untrusted text such as nicks and display names can't add structure to the system prompt.
- No change when there's no daemon context.

**Non-Goals:**
- Per-surface guidance configurable from Nix. Persona files already handle voice and style. This block is factual and fixed.
- Changing how the anonymous `--settings` JSON is built.

## Decisions

### 1. Pass context as environment variables, compose it in the wrapper

The dispatcher sets these on the subprocess:

| Variable | Value |
|---|---|
| `COMPANION_SURFACE` | surface id, e.g. `openai`, `discord`, `xmpp`, `email`, `cli` |
| `COMPANION_TRUST` | `owner` or `anonymous` |
| `COMPANION_PLACE` | optional, sanitized, e.g. `direct message`, `group chat room xojabo@muc…` |
| `COMPANION_SENDER` | optional, sanitized, e.g. `keith#0`, `Libby` |
| `COMPANION_EPHEMERAL` | `1` when the session isn't retained |

The wrapper turns them into a `## Current channel` section and appends it to `$PERSONA` before the single `--append-system-prompt`.

**Alternatives:**
- *A second `--append-system-prompt` from the dispatcher.* It's not clear Claude Code accepts the flag twice. If it keeps only the last one, the persona silently disappears.
- *Prefixing the message text.* It gets saved into the resumed transcript and re-read every turn, and it mixes metadata with what the user actually said.
- *Building the block in Rust and passing it as one variable.* It works, but then the guidance text lives in the daemon while the rest of the prompt lives in the wrapper. Keeping it in the wrapper keeps all system-prompt composition in one place.

### 1a. Also add a header to every message (added after the first deploy)

The first live test showed that Claude Code 2.1.340 keeps a session's original system prompt on `--resume` and ignores a new `--append-system-prompt`. Long-lived sessions, like a Discord DM pinned for months, never saw the section. In a group room the section would freeze on whoever spoke first. So the dispatcher also prepends a one-line `[channel: surface · place · trust · from sender (unverified) · ephemeral]` header to every message. That's the "prefix the message" option this design first rejected. It does end up in the transcript, but it's one line, and the record of who said what is worth having there anyway. The system-prompt section still carries the guidance for fresh sessions and explains the header. A sender can type a fake header further down their own message, so the section says only the first line comes from the daemon. Trust is enforced by permissions regardless.

### 2. Sanitize in the dispatcher

`ChannelContext::clean()` replaces control characters and line breaks with spaces, collapses runs of whitespace, and truncates to 80 characters at a char boundary, adding `…`. It runs in Rust, where it's unit-tested, before anything reaches the environment. The wrapper also labels sender and place as "unverified, as reported by the channel".

### 3. `TurnRequest.context: ChannelContext` with `Default`

`ChannelContext { place: Option<String>, sender: Option<String>, ephemeral: bool }`. Surface and trust already live on `TurnRequest`. Channels fill in what they know:

- Discord: DM → place `direct message`. Guild → `server channel <channel id>`. Sender is `msg.author.name`.
- XMPP: DM → `direct message`, sender is the bare JID. MUC → `group chat room <room>`, sender is the nick.
- Email: place `email thread`, sender is the from address.
- Gateway: place `voice assistant (Home Assistant)`, `ephemeral = matches!(policy, Ephemeral)`.
- D-Bus: default, no place or sender. The surface id is enough.

### 4. Guidance text, factual and character-free

The wrapper uses a `case "$COMPANION_SURFACE"` with one short paragraph for each of `openai`, `xmpp`, `discord` and `email`. Adding a group-room line when `$COMPANION_PLACE` starts with `group chat` or `server channel` keeps that logic out of each channel. An ephemeral line and an anonymous-trust line are added as their own paragraphs. The persona layer adds voice on top.

### 5. Skip spokes in the wrapper when trust isn't `owner`

```
if [ -f "$SPOKE_CONFIG" ] && { [ -z "${COMPANION_TRUST:-}" ] || [ "$COMPANION_TRUST" = owner ]; }
```

This fails closed: any unrecognised trust value skips spokes. Unset means terminal use, so spokes load.

**Alternative:** enumerate spoke tools into the anonymous deny list. That needs a tool-name table per spoke kept in sync by hand, for servers that are never in the gateway registry. And the result would be worse: the tools would still be configured, just hidden. Not loading the server is simpler and stricter.

### 6. Remove Telegram with `mkRemovedOptionModule`

`imports = [ (lib.mkRemovedOptionModule [ "services" "cairn-companion" "channels" "telegram" ] "…the bot token leaked; use channels.discord") ]`. A config that still sets the option fails eval with that message instead of a generic "option does not exist". Test fixtures that only use `"telegram"` as an arbitrary surface string are renamed to a live surface where it's cheap, and otherwise left alone.

## Risks / Trade-offs

- **[Risk]** The wrapper is also the user's interactive entry point, and a stray `COMPANION_SURFACE` in their shell would add a bogus block. → **Mitigation:** the dispatcher sets these variables explicitly on the subprocess. A user who exports them by hand gets what they asked for.
- **[Risk]** Guidance text grows into a second persona. → **Mitigation:** the spec says the guidance is factual and character-free. Keep each paragraph to two or three lines.
- **[Trade-off]** The skipped spoke config is invisible in the argv tests, since the wrapper is shell. → An `env`-capturing mock in the dispatcher tests checks the variables, and a wrapper check (`nix build` plus a fake `claude` on PATH) checks the resulting args.

## Migration Plan

Deploy companion-core and the home-manager module to mini and edge together. Nothing to migrate: no fleet host sets `channels.telegram`. To roll back, revert the commit and rebuild.
