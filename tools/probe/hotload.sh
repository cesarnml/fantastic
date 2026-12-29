#!/bin/bash
# Apple in charge. CPU and GPU busy until 150 s after the fans start (8 min at most, or battery at 35%), then 90 s of cooldown.
cd "$(dirname "$0")" || exit 1
pids=(); log=
stop() { for p in "${pids[@]}"; do kill "$p" 2>/dev/null; done; pids=(); }
trap 'stop; [ -n "$log" ] && kill "$log" 2>/dev/null' EXIT
trap 'exit 1' TERM INT HUP
key() { ./bin/smcread list "$1" | awk '{print int($NF)}'; }
battery() { pmset -g batt | grep -oE '[0-9]+%' | tr -d %; }
[ "$(key F0Md)" = 1 ] && { echo "another app holds the fans"; exit 1; }
./bin/smcread watch 1 F0Tg F1Tg F0Ac F1Ac F0Md F1Md PSTR $(awk '/^T/ && $NF!=0 {print $1}' data/all.txt) > data/hot.csv & log=$!
sleep 3
for i in 1 2 3 4 5 6 7 8 9; do nice -n 10 /usr/bin/yes > /dev/null & pids+=($!); done
./bin/gpuload 480 & pids+=($!)
SECONDS=0; on=
while [ $SECONDS -lt 480 ]; do
  sleep 2
  [ "$(battery)" -le 35 ] && { echo "battery at 35%"; break; }
  if [ -z "$on" ] && [ "$(key F0Tg)" -gt 0 ]; then on=$SECONDS; echo "fans asked to start at ${on}s"; fi
  [ -n "$on" ] && [ $((SECONDS-on)) -ge 150 ] && break
done
pmset -g therm; stop; echo "load off after ${SECONDS}s"
sleep 90
