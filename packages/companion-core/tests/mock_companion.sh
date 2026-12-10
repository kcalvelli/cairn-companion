#!/usr/bin/env bash
# Mock companion script for integration tests.
# Emits canned stream-json output that mimics real claude behavior.
#
# Modes (set via MOCK_MODE env var):
#   normal   — legacy: init + assistant + result/success (default)
#   error    — init + result/error
#   crash    — exits non-zero with no stream-json
#   slow     — like normal but sleeps 2s before result (for cancellation tests)
#   partial  — init + stream_event/content_block_delta deltas + the legacy
#              assistant event (which the dispatcher must dedupe against the
#              streamed deltas) + result/success. Mimics real claude with
#              --include-partial-messages.
#   argv     — like normal, but FIRST writes the full received argv
#              (one arg per line, NUL-separator unsafe but fine for tests)
#              to $MOCK_ARGV_FILE. Used by the trust-level regression
#              tests to assert the dispatcher passed --permission-mode
#              dontAsk and the right --settings JSON.
#   env      — like normal, but FIRST writes every COMPANION_* channel
#              context var (KEY=VALUE per line, sorted) to $MOCK_ENV_FILE.
#              Used to assert the dispatcher lowers ChannelContext.

MODE="${MOCK_MODE:-normal}"
SESSION_ID="${MOCK_SESSION_ID:-deadbeef-1234-5678-9abc-def012345678}"

case "$MODE" in
  normal)
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"assistant","message":{"content":[{"text":"Hello from "}]}}'
    echo '{"type":"assistant","message":{"content":[{"text":"mock companion."}]}}'
    echo '{"type":"result","subtype":"success","result":"Hello from mock companion."}'
    ;;
  error)
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"result","subtype":"error","error":"something went wrong"}'
    ;;
  crash)
    exit 1
    ;;
  resume_aware)
    # Simulate a GC'd --resume target. If the dispatcher asks us to resume a
    # session, bail exactly like real claude-code does when the transcript is
    # gone ("No conversation found") — non-zero exit, nothing on stdout. With
    # no --resume, start a fresh session normally. Drives the stale-resume
    # fallback test.
    for a in "$@"; do
      if [ "$a" = "--resume" ]; then
        echo "No conversation found with session ID" >&2
        exit 1
      fi
    done
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"assistant","message":{"content":[{"text":"fresh start"}]}}'
    echo '{"type":"result","subtype":"success","result":"fresh start"}'
    ;;
  slow)
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"assistant","message":{"content":[{"text":"thinking..."}]}}'
    sleep 2
    echo '{"type":"result","subtype":"success","result":"thinking..."}'
    ;;
  argv)
    if [ -n "$MOCK_ARGV_FILE" ]; then
      : > "$MOCK_ARGV_FILE"
      for a in "$@"; do
        printf '%s\n' "$a" >> "$MOCK_ARGV_FILE"
      done
    fi
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"assistant","message":{"content":[{"text":"argv mock"}]}}'
    echo '{"type":"result","subtype":"success","result":"argv mock"}'
    ;;
  env)
    if [ -n "$MOCK_ENV_FILE" ]; then
      env | grep -E '^COMPANION_(SURFACE|TRUST|PLACE|SENDER|EPHEMERAL)=' | sort > "$MOCK_ENV_FILE"
    fi
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"assistant","message":{"content":[{"text":"env mock"}]}}'
    echo '{"type":"result","subtype":"success","result":"env mock"}'
    ;;
  partial)
    echo '{"type":"system","subtype":"init","session_id":"'"$SESSION_ID"'","model":"claude-sonnet-4-20250514"}'
    echo '{"type":"stream_event","event":{"type":"message_start","message":{"id":"msg_test","type":"message","role":"assistant","content":[]}}}'
    echo '{"type":"stream_event","event":{"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}}'
    echo '{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello "}}}'
    echo '{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"streaming "}}}'
    echo '{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"world"}}}'
    echo '{"type":"assistant","message":{"content":[{"text":"Hello streaming world"}]}}'
    echo '{"type":"stream_event","event":{"type":"content_block_stop","index":0}}'
    echo '{"type":"stream_event","event":{"type":"message_stop"}}'
    echo '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed"}}'
    echo '{"type":"result","subtype":"success","result":"Hello streaming world"}'
    ;;
esac
