# anonymous-tool-surface Specification

## Purpose

Defines which tools an anonymous-trust turn can see, so untrusted surfaces aren't shown tools they can't use and can't be talked into asking for them.

## Requirements

### Requirement: Anonymous turns load no spoke servers

Anonymous-trust turns SHALL NOT load any spoke MCP server, local or fleet peer. Spoke tools SHALL NOT appear in the model's tool list on those turns. Owner-trust turns and interactive terminal use SHALL keep loading spokes as before.

#### Scenario: Anonymous voice turn

- **WHEN** the daemon runs an anonymous-trust turn and a spoke config file exists
- **THEN** the companion is started without the spoke config, and no `*-companion-*` tool is offered to the model

#### Scenario: Owner Discord DM

- **WHEN** the daemon runs an owner-trust turn
- **THEN** the companion is started with the spoke config, same as today

#### Scenario: Terminal use

- **WHEN** a user runs `companion` directly with no daemon context
- **THEN** spokes load as before
