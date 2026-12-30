#!/usr/bin/env bash

# tmux_fullscreen_info.sh for herdr's status bar (ui.tab_bar_right in herdr's config.toml).
# herdr doesn't tell status commands how big the client is, so ask the terminal it runs in.

# "COLS ROWS CELL_WIDTH_PX CELL_HEIGHT_PX" of a tty
tty_size() {
  python3 -I -c '
import fcntl, os, struct, sys, termios
fd = os.open(sys.argv[1], os.O_RDONLY | os.O_NOCTTY | os.O_NONBLOCK)
rows, cols, w, h = struct.unpack("HHHH", fcntl.ioctl(fd, termios.TIOCGWINSZ, bytes(8)))
print(cols, rows, w // cols, h // rows)
' "$1" 2>/dev/null
}

for pid in $(pgrep -u "$UID" -x herdr); do
  tty=$(readlink "/proc/$pid/fd/0")
  [[ $tty == /dev/pts/* ]] || continue # the server
  grep -qz '^HERDR_ENV=' "/proc/$pid/environ" 2>/dev/null && continue # herdr command run inside a pane

  read -r cols rows cw ch < <(tty_size "$tty") || continue
  info=$("$(dirname "$0")/tmux_fullscreen_info.sh" "$cols" "$rows" "$cw" "$ch")
  if [ -n "$info" ]; then
    echo "${info% | }" # herdr adds the separator itself
    exit
  fi
done
