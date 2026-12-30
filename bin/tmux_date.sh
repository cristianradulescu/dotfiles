#!/usr/bin/env bash

# Clock for the tmux/herdr status bar: local date and time, then "LABEL HH:MM" for each extra zone.
# A zone that is on another day than the local one gets a -1/+1 suffix.

# Ordered list of "LABEL=TZ" entries shown after the local time
zones=()

if [ -f "$HOME/.zshrc_work" ]; then
  zones+=("CH=Europe/Zurich" "UTC=UTC")
fi

# One timestamp for everything, so the zones can't disagree when the minute changes
printf -v now '%(%s)T' -1
printf -v today '%(%F)T' "$now"
printf '%(%a %d %b %H:%M)T ' "$now"

for z in "${zones[@]}"; do
  TZ=${z#*=} printf -v there '%(%F %H:%M)T' "$now"
  day=
  [[ ${there% *} < $today ]] && day=-1
  [[ ${there% *} > $today ]] && day=+1
  printf '· %s %s%s ' "${z%%=*}" "${there#* }" "$day"
done
