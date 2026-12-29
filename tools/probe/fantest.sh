#!/bin/bash
# Fan tests, no CPU load. They need your password, because only root may set fan speeds.
#   fantest.sh          about 40 s: raise the minimum, then take and return the fans twice
#   fantest.sh listen   the fans step up from about 1500 RPM until you press Return
cd "$(dirname "$0")" || exit 1
if pgrep -xq "Macs Fan Control"; then echo "Please quit Macs Fan Control first."; exit 1; fi
make -s || exit 1
mkdir -p data
log=
trap '[ -n "$log" ] && kill "$log" 2>/dev/null' EXIT
sudo -v || exit 1
if [ "$1" = listen ]; then
  read -r -p "Sit as you normally do, somewhere quiet, then press Return to start. "
  sudo ./bin/fanwrite ladder 2>&1 | tee data/ladder.txt
  exit
fi
./bin/smcread watch 0.5 F0Tg F1Tg F0Ac F1Ac F0Md F1Md F0Mn F1Mn PSTR > data/write.csv & log=$!
{
  echo "== minimum";  sudo ./bin/fanwrite minimum
  echo "== hold 1";   sudo ./bin/fanwrite hold 2500 2700 15
  sleep 3
  echo "== hold 2";   sudo ./bin/fanwrite hold 2000 2000 8
} 2>&1 | tee data/write.txt
sleep 3
echo "Done. Tell Claude it finished."
