# Spec Delta

## MODIFIED Requirements

### Requirement: Channel adapter state check

The daemon SHALL expose, over D-Bus, the connection state of every
enabled channel adapter (XMPP, email, Discord). The `doctor`
command SHALL report each enabled channel's state as one of `connected`,
`reconnecting`, or `down`, including the last error string when not
connected. Channels that are not enabled SHALL NOT appear in the report.

#### Scenario: An enabled channel is connected

- **WHEN** an enabled channel adapter holds a live connection to its
  upstream service
- **THEN** that channel is reported `OK` with state `connected`

#### Scenario: An enabled channel is retrying

- **WHEN** an enabled channel adapter has lost its connection and is in
  backoff-retry
- **THEN** that channel is reported `WARN` with state `reconnecting` and
  the last error

#### Scenario: A disabled channel

- **WHEN** a channel adapter is not enabled in configuration
- **THEN** that channel does not appear in the report
