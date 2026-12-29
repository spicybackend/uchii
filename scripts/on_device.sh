# Sent to the handheld by device.sh and run by bash there.
set -u
APP=$HOME/.local/lib/uchii/uchii
LOGS=$HOME/.local/share/uchii/logs

# An SSH session knows nothing of the screen: borrow that from Steam.
join_session() {
  local pid line
  pid=$(pgrep -u "$(id -u)" -x steam | head -n 1)
  [ -n "$pid" ] || return 1
  while IFS= read -r -d '' line; do
    case $line in
      DISPLAY=* | WAYLAND_DISPLAY=* | GAMESCOPE_WAYLAND_DISPLAY=* | XAUTHORITY=* | DBUS_SESSION_BUS_ADDRESS=* | XDG_RUNTIME_DIR=*) export "${line?}" ;;
    esac
  done < "/proc/$pid/environ"
  export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
}

# The socket of Game Mode stays behind after a switch to the desktop.
game_mode() { pgrep -u "$(id -u)" -x 'gamescope(-wl)?' > /dev/null; }

running() { pgrep -u "$(id -u)" -f "^$APP" | head -n 1; }

# The number Steam gave the Uchii shortcut, in the form rungameid takes.
steam_id() {
  python3 - "$HOME"/.local/share/Steam/userdata/*/config/shortcuts.vdf <<'PY'
import re, struct, sys
for name in sys.argv[1:]:
    try:
        data = open(name, "rb").read()
    except OSError:
        continue
    m = re.search(rb"\x02appid\x00(.{4})\x01appname\x00uchii\x00", data, re.S | re.I)
    if m:
        print(struct.unpack("<I", m.group(1))[0] << 32 | 0x02000000)
        break
PY
}

case ${1:-} in
  stop)
    pid=$(running)
    [ -n "$pid" ] || exit 0
    kill "$pid"
    for _ in $(seq 50); do kill -0 "$pid" 2> /dev/null || break; sleep 0.1; done
    kill -9 "$pid" 2> /dev/null
    echo "Stopped." ;;
  start)
    id=$(steam_id)
    [ -n "$id" ] || { echo "Uchii is not in Steam yet. Add it in Desktop Mode, or restart Steam if you just did."; exit 0; }
    join_session || { echo "Steam is not running there."; exit 1; }
    env -u LD_PRELOAD -u LD_LIBRARY_PATH steam "steam://rungameid/$id" > /dev/null 2>&1 < /dev/null &
    for _ in $(seq 40); do [ -n "$(running)" ] && { echo "Uchii is running."; exit 0; }; sleep 0.5; done
    echo "Steam was asked, but Uchii did not start within 20 seconds."; exit 1 ;;
  shot)
    join_session || { echo "Steam is not running there." >&2; exit 1; }
    out=$(mktemp -u /tmp/uchii-XXXXXX.png)
    if game_mode; then
      # 3 is every layer, so menus over a game show too. gamescopectl takes
      # no notice of that number, and gamescope picks the file itself.
      out=/tmp/gamescope.png; rm -f "$out"
      DISPLAY=:0 xprop -root -f GAMESCOPECTRL_DEBUG_REQUEST_SCREENSHOT 32c -set GAMESCOPECTRL_DEBUG_REQUEST_SCREENSHOT 3
    elif command -v spectacle > /dev/null; then
      spectacle -b -n -f -o "$out" > /dev/null 2>&1 < /dev/null
    elif command -v import > /dev/null; then
      # GNOME lets no script take a picture of the screen, so only Uchii's window.
      import -window Uchii "$out" > /dev/null 2>&1 < /dev/null
    fi
    # Written in the background: wait until its size settles.
    was=-1
    for _ in $(seq 40); do
      now=$(stat -c %s "$out" 2> /dev/null || echo 0)
      [ "$now" -gt 0 ] && [ "$now" = "$was" ] && { echo "$out"; exit 0; }
      was=$now; sleep 0.25
    done
    echo "Could not take a picture." >&2; exit 1 ;;
  log)
    for f in "$LOGS"/*.log; do echo "== $f"; cat "$f"; done
    echo "== crashes"; coredumpctl list --no-pager "$APP" 2>&1 | tail -n 5 ;;
  info)
    . /etc/os-release; echo "$PRETTY_NAME, kernel $(uname -r)"
    cat /sys/devices/virtual/dmi/id/product_{name,version} 2> /dev/null | paste -sd ' '
    game_mode && echo "Game Mode" || echo "Desktop Mode, or nobody signed in"
    for b in /sys/class/power_supply/*; do [ -r "$b/capacity" ] && echo "battery $(basename "$b"): $(cat "$b/capacity")% $(cat "$b/status" 2> /dev/null)"; done
    echo "controllers:"; awk -F'"' '/^N:/{n=$2} /^H:.*js[0-9]/{print "  " n}' /proc/bus/input/devices
    pid=$(running)
    if [ -n "$pid" ]; then
      a=$(awk '{print $14+$15}' "/proc/$pid/stat"); sleep 3; b=$(awk '{print $14+$15}' "/proc/$pid/stat")
      echo "Uchii: $(((b - a) * 100 / $(getconf CLK_TCK) / 3))% of one core, $(awk '/^Pss:/{print int($2/1024)}' "/proc/$pid/smaps_rollup") MB"
    else
      echo "Uchii is not running"
    fi ;;
esac
