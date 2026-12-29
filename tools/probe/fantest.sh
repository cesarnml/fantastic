#!/bin/bash
# Two short fan tests, no CPU load. Needs your password, because only root may set fan speeds.
#   1. About 40 s: can the minimum be raised, and how quickly can we take and return the fans?
#   2. The fans step up from about 1500 RPM until you press Return.
cd "$(dirname "$0")" || exit 1
if pgrep -xq "Macs Fan Control"; then echo "Please quit Macs Fan Control first."; exit 1; fi
make -s || exit 1
mkdir -p data
log=
trap '[ -n "$log" ] && kill "$log" 2>/dev/null' EXIT
sudo -v || exit 1
./bin/smcread watch 0.5 F0Tg F1Tg F0Ac F1Ac F0Md F1Md F0Mn F1Mn PSTR > data/write.csv & log=$!
{
  echo "== minimum";  sudo ./bin/fanwrite minimum
  echo "== hold 1";   sudo ./bin/fanwrite hold 2500 2700 15
  sleep 3
  echo "== hold 2";   sudo ./bin/fanwrite hold 2000 2000 8
} 2>&1 | tee data/write.txt
sleep 3
echo
read -r -p "Now the listening test. Sit as you normally do, then press Return to start. "
sudo ./bin/fanwrite ladder 2>&1 | tee data/ladder.txt
echo "Done. The fans are back with macOS. Tell Claude it finished."
