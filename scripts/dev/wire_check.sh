#!/bin/zsh
# Hold the Line with friends, on one Mac: a host and one or two friends without a window, and what a child would notice.
#   scripts/dev/wire_check.sh                 every test
#   scripts/dev/wire_check.sh late rough      only these
# The tests and what they look at are in wire_check.py. WIRE_GATE="a command" is run before every copy that's started (a queue on a busy Mac).
exec python3 -I "$(dirname $0)/wire_check.py" "$@"
