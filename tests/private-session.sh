#!/bin/sh
# usage: private-session.sh <dbus-run-session> <test program>
# Runs the test on a session bus of its own, with a temporary home. The services the bus starts
# (evolution-data-server) get the same home, so no real account or keyring is seen.
home=$(mktemp -d) || exit 1
trap 'rm -rf "$home"' EXIT
export HOME="$home"
export TEST_HOME="$home"
export XDG_CONFIG_HOME="$home/config" XDG_DATA_HOME="$home/data" XDG_CACHE_HOME="$home/cache"
export XDG_RUNTIME_DIR="$home/run"
mkdir -m 700 "$XDG_RUNTIME_DIR"
# No system services either
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/no-system-bus"
export GSETTINGS_BACKEND=memory GDK_DEBUG=no-portals ADW_DISABLE_PORTAL=1 GIO_USE_VFS=local
"$1" -- "$2"
