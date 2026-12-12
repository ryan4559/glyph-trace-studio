#!/bin/sh
# OpenSCAD 2026.10.11 bundles Qt 6.8.4, which treats an unreadable NEON
# flag as a missing CPU feature and aborts even for --version.
if [ "$(/usr/sbin/sysctl -n hw.optional.neon)" != 1 ]; then
    echo "Cannot confirm hw.optional.neon=1. OpenSCAD was not started. Check sandbox permissions." >&2
    exit 1
fi

exec /usr/bin/arch -arm64 openscad "$@"
