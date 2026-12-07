#!/usr/bin/env bash
# PostToolUse hook (Edit|Write): run clang-format on C/C++ files Claude changed,
# so its edits always follow the BARR-C layout in .clang-format.
f="$(jq -r '.tool_input.file_path // empty')"
case "$f" in
    *.c|*.h|*.cpp|*.hpp) [ -f "$f" ] && clang-format -i "$f" ;;
esac
exit 0
