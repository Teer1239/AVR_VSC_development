#!/usr/bin/env bash
# PreToolUse hook (Bash): stop Claude from changing fuses, lock bits or their SAM
# equivalents. A wrong value can disable JTAG/ISP/SWD or the clock and lock you out
# of the chip.
#   AVR: avrdude -U <fuse|lock>:w..., make ocd-enable
#   SAM: OpenOCD commands that write the NVM user row / user page (fuses), the
#        security bit, the bootloader protection or GPNVM bits.
# Exit code 2 blocks the command and shows the message to Claude.
cmd="$(jq -r '.tool_input.command // empty')"
if printf '%s' "$cmd" | grep -Eiq '(fuse|lock)[^[:space:]]*:w|make[^;&|]*\bocd-enable\b'; then
    echo "Blocked by project rule: writing fuses or lock bits is done by a human only. Ask the user to run it." >&2
    exit 2
fi
if printf '%s' "$cmd" | grep -Eiq '(at91samd|atsame5|atsamv)[^;&|]*\b(set-security|nvmuserrow|userpage|bootloader|gpnvm)\b'; then
    echo "Blocked by project rule: writing SAM user row/page (fuses), security, bootloader or GPNVM bits is done by a human only. Ask the user to run it." >&2
    exit 2
fi
exit 0
