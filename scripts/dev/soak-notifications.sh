#!/usr/bin/env bash
# Notification soak: floods the shell's notification server and samples the
# quickshell RSS curve. With the NotifData reclaim fix, RSS must plateau once
# the 50-entry active cap starts dismissing (each close destroys its wrapper);
# with the leak present it climbs linearly with the flood size.
# A warmup batch runs before the baseline so one-time costs (toast window
# loader, icon theme, JS engine growth) land outside the measurement —
# otherwise a cold first run false-fails on infrastructure allocation.
# Usage: scripts/dev/soak-notifications.sh [count]   (default 300)
set -euo pipefail

COUNT="${1:-300}"
BATCH=50

QS_PID="$(pgrep -n -x qs || true)"
if [[ -z "$QS_PID" ]]; then
	echo "error: quickshell (qs) is not running" >&2
	exit 1
fi
if ! command -v notify-send >/dev/null 2>&1; then
	echo "error: notify-send not found" >&2
	exit 1
fi

rss_kb() { awk '/VmRSS/{print $2}' "/proc/$1/status"; }

# Warmup batch: pays the one-time loader/infra cost before the baseline
echo "warming up: $BATCH notifications (one-time loader/infra cost)..."
for ((i = 0; i < BATCH; i++)); do
	notify-send -a "Soak" "Warmup $i" "filler body $i" -t 200 >/dev/null
done
sleep 8

BASE="$(rss_kb "$QS_PID")"
echo "quickshell pid $QS_PID, baseline RSS: ${BASE} kB"
echo "flooding $COUNT notifications in batches of $BATCH..."

sent=0
while ((sent < COUNT)); do
	for ((i = 0; i < BATCH && sent < COUNT; i++, sent++)); do
		notify-send -a "Soak" "Soak $sent" "filler body $sent" -t 200 >/dev/null
	done
	sleep 1
	echo "  sent=$sent rss=$(rss_kb "$QS_PID") kB"
done

# Let cap dismissals, server-side closes and the deferred wrapper destroys flush
sleep 8
SETTLED="$(rss_kb "$QS_PID")"
GROWTH=$((SETTLED - BASE))
echo "settled RSS: ${SETTLED} kB (growth: ${GROWTH} kB)"
if ((GROWTH < 15360)); then
	echo "PASS: RSS stable after flood (growth < 15 MB)"
else
	echo "FAIL: RSS grew ${GROWTH} kB — wrappers are likely not being reclaimed"
	exit 1
fi
