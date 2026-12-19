#!/bin/sh
# Serialize access to the shared iOS Simulator and physical device.
# Usage: Scripts/sim-lock.sh <command> [args...]
# Builds that do not touch a simulator/device (generic simulator build) should NOT use this lock.
set -e
LOCK="/private/tmp/montra-simulator-device.lock"
exec python3 -c 'import fcntl, os, sys
lock_path = sys.argv[1]
handle = open(lock_path, "a+")
fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
sys.stderr.write("[sim-lock] acquired\n")
sys.stderr.flush()
os.execvp(sys.argv[2], sys.argv[2:])
' "$LOCK" "$@"
