#!/usr/bin/env bash
# PreToolUse hook (Bash): stop Claude from changing fuses or lock bits.
# A wrong fuse value can disable JTAG/ISP or the clock and lock you out of the chip.
# Exit code 2 blocks the command and shows the message to Claude.
cmd="$(jq -r '.tool_input.command // empty')"
if printf '%s' "$cmd" | grep -Eiq '(fuse|lock)[^[:space:]]*:w|make[^;&|]*\bocd-enable\b'; then
    echo "Blocked by project rule: writing fuses or lock bits is done by a human only. Ask the user to run it." >&2
    exit 2
fi
exit 0
