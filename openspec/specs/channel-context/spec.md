# channel-context Specification

## Purpose

Tells the companion which channel a turn arrived on, how far the sender is trusted, where the conversation is happening, and who sent it, so replies fit the medium and refusals fit the audience.

## Requirements

### Requirement: Turns carry channel context

Every turn the daemon dispatches SHALL carry its surface id, its trust tier, and, when the channel knows them, a place description, a sender label, and whether the session is ephemeral.

#### Scenario: Discord DM from an allowlisted user

- **WHEN** an allowlisted user DMs the bot on Discord
- **THEN** the turn's context has surface `discord`, trust `owner`, a place identifying a direct message, and the sender's Discord username

#### Scenario: XMPP group room message

- **WHEN** a member of a joined MUC addresses the bot
- **THEN** the turn's context has surface `xmpp`, trust `anonymous`, a place naming the room, and the sender's nick

#### Scenario: Voice request under an ephemeral session policy

- **WHEN** the OpenAI gateway handles a request while its session policy is `ephemeral`
- **THEN** the turn's context has surface `openai`, trust `anonymous`, no sender, and is marked ephemeral

### Requirement: Channel context reaches the model

When a turn carries channel context, the companion's system prompt SHALL include a "current channel" section stating the surface, the trust tier, and, when present, the place and sender. When there is no channel context, as when the companion runs from a terminal, no section SHALL be added.

#### Scenario: Daemon turn

- **WHEN** the daemon runs a turn for any surface
- **THEN** the system prompt contains a current-channel section naming that surface and trust tier

#### Scenario: Interactive terminal use

- **WHEN** a user runs `companion` directly in a shell
- **THEN** the system prompt contains no current-channel section

### Requirement: Every message carries a channel header

Each message the daemon hands to the model SHALL begin with a single `[channel: ...]` line giving the surface, the place if known, the trust tier, the sender if known (marked unverified), and whether the session is ephemeral. This holds on resumed sessions, whose system prompt Claude Code does not refresh.

#### Scenario: Resumed session from before this change

- **WHEN** a Discord DM resumes a session created before channel context existed
- **THEN** the model still sees `[channel: discord · direct message · owner · from <user> (unverified)]` as the first line of the message

#### Scenario: Different speakers in one group room

- **WHEN** two members of the same MUC address the companion one after the other in a single session
- **THEN** each message's header names that message's sender, not the first speaker's

### Requirement: Untrusted sender labels are sanitized

Place and sender values SHALL be stripped of control characters and line breaks, capped in length, and presented as unverified, so a display name cannot inject structure into the system prompt.

#### Scenario: Display name with embedded newlines

- **WHEN** a sender's display name contains line breaks and markdown headings
- **THEN** the current-channel section shows it on a single line, truncated if long, and labeled unverified

### Requirement: Surface-specific guidance

The current-channel section SHALL include guidance for the surface. Voice (`openai`) replies are spoken: plain sentences, no markdown or lists, brief, and the speaker is unknown. Group rooms have several readers. Email replies read as email. Chat surfaces may use markdown. The guidance SHALL contain no character voice.

#### Scenario: Voice turn

- **WHEN** a turn arrives on surface `openai`
- **THEN** the guidance says the reply is spoken aloud, must avoid markdown, lists, code and URLs, and that the speaker cannot be identified

#### Scenario: Unknown surface id

- **WHEN** a turn arrives on a surface id with no specific guidance
- **THEN** the section still names the surface and trust tier, with no surface guidance

### Requirement: Ephemeral sessions are disclosed

When a turn is marked ephemeral, the guidance SHALL say that nothing from the exchange is kept after the reply and that the companion must not promise to remember anything.

#### Scenario: Ephemeral voice turn

- **WHEN** a voice turn is marked ephemeral
- **THEN** the guidance says the conversation is not retained

### Requirement: Untrusted turns get refusal guidance

On anonymous-trust turns, the guidance SHALL say that the sender is not the owner, that tools are restricted, and that memory cannot be saved from this channel. It SHALL tell the companion to decline briefly, without naming permission modes, tools or configuration, and without suggesting anyone grant access.

#### Scenario: Anonymous request needing a denied tool

- **WHEN** an anonymous turn asks for something only a denied tool could do
- **THEN** the system prompt already tells the companion to say it can't do that from here, without explaining why in technical terms
