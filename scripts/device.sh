#!/usr/bin/env bash
# Works with Uchii on the handheld over SSH.
#
#   scripts/device.sh setup user@host   remember the handheld and copy your SSH key to it
#   scripts/device.sh push              build, send, install, restart
#   scripts/device.sh start | stop      through Steam, as from the library
#   scripts/device.sh logs              follow Uchii's log
#   scripts/device.sh shot [file.png]   what is on its screen now
#   scripts/device.sh info              system, battery, controllers, Uchii's use
#   scripts/device.sh report            info, log, crashes and a screenshot in one folder
set -euo pipefail
cd "$(dirname "$0")/.."
WHAT=${1:-help}; shift || true
SSH=(ssh -o ConnectTimeout=8 -o ServerAliveInterval=15 ${UCHII_SSH_OPTS:-})

if [[ $WHAT == help || $WHAT == -h || $WHAT == --help ]]; then sed -n '2,12s/^# \{0,1\}//p' "$0"; exit 0; fi
if [[ $WHAT == setup ]]; then
  [[ -n ${1:-} ]] || { echo "usage: scripts/device.sh setup user@host" >&2; exit 2; }
  ssh-copy-id ${UCHII_SSH_OPTS:-} "$1"
  echo "$1" > .device
  "${SSH[@]}" -o BatchMode=yes "$1" true && echo "Connected to $1. Next: scripts/device.sh push"
  exit
fi
DEVICE=${UCHII_DEVICE:-$(cat .device 2> /dev/null || true)}
[[ -n $DEVICE ]] || { echo "No handheld yet: scripts/device.sh setup user@host" >&2; exit 2; }

# Runs scripts/on_device.sh there, without leaving a copy behind.
there() { "${SSH[@]}" "$DEVICE" bash -s -- "$@" < scripts/on_device.sh; }

shot() { # <file>
  local far
  far=$(there shot)
  "${SSH[@]}" "$DEVICE" "cat '$far'; rm -f '$far'" > "$1"
  [[ -s $1 ]] || { echo "No picture came back." >&2; return 1; }
  echo "$1"
}

case $WHAT in
  push)
    scripts/build.sh linux
    FILE=$(ls -t dist/uchii-*-linux-x86_64.tar.gz | sed -n 1p)
    there stop
    "${SSH[@]}" "$DEVICE" 'set -e; d=$(mktemp -d); trap "rm -rf $d" EXIT; tar xzf - -C "$d"; "$d"/uchii-*/install.sh' < "$FILE"
    there start ;;
  start | stop | info) there "$WHAT" ;;
  logs) "${SSH[@]}" -t "$DEVICE" 'tail -n 60 -F ~/.local/share/uchii/logs/godot.log' ;;
  shot) mkdir -p from-device; shot "${1:-from-device/$(date +%H%M%S).png}" ;;
  report)
    D=from-device/report-$(date +%Y%m%d-%H%M%S); mkdir -p "$D"
    there info > "$D/info.txt" || true
    there log > "$D/uchii.log" || true
    shot "$D/screen.png" || true
    echo "$D" ;;
  *) echo "Unknown: $WHAT. Try scripts/device.sh help" >&2; exit 2 ;;
esac
