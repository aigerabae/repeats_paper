#!/usr/bin/env bash
# Memory watchdog: our benchmark jobs give way to colleagues' work on a shared machine.
# Every 30 s it reads the machine's available memory (MemAvailable in /proc/meminfo).
#   available < STOP_ONE_GB  -> stop OUR container using the most memory (frees the most, fastest);
#                               re-checks after 60 s and stops the next one if still low
#   available < STOP_ALL_GB  -> stop ALL our containers at once
# "Our" containers = those pinned to one of our slots (config/machine.env SLOTS). Colleagues' jobs are not
# pinned to exactly those CPU sets, so they are never touched.
# Every action is written to runs/watchdog.log. A stopped run is logged as failed by its own run script
# and has to be restarted by hand later.
#
#   tmux new -d -s watchdog "bash $PWD/tools/memory_watchdog.sh"     (from the repository folder)
#   tail runs/watchdog.log            # what it has done
#   tmux kill-session -t watchdog     # turn it off

REPO=$(cd "$(dirname "$0")/.." && pwd)
source "${MACHINE_ENV:-$REPO/config/machine.env}"
STOP_ONE_GB=${STOP_ONE_GB:-80}
STOP_ALL_GB=${STOP_ALL_GB:-40}
LOG=$BASE/runs/watchdog.log
OUR_SLOTS=$(for s in $SLOTS; do v=${s#*=}; printf '%s ' "${v%%:*}"; done)

log() { echo "$(date '+%F %T')  $*" | tee -a "$LOG"; }
avail_gb() { awk '/^MemAvailable:/{printf "%d", $2/1048576}' /proc/meminfo; }

ours() {   # our running containers: "<mem bytes> <id> <image>", largest first
  for c in $(docker ps -q); do
    cs=$(docker inspect -f '{{.HostConfig.CpusetCpus}}' $c 2>/dev/null)
    case " $OUR_SLOTS " in *" $cs "*) ;; *) continue ;; esac
    mem=$(docker stats --no-stream --format '{{.MemUsage}}' $c | awk '{v=$1; u=v; gsub(/[0-9.]/,"",u); gsub(/[A-Za-z]/,"",v);
          m=(u=="GiB")?2^30:(u=="MiB")?2^20:(u=="KiB")?2^10:1; printf "%d", v*m}')
    echo "$mem $c $(docker inspect -f '{{.Config.Image}}' $c | sed 's|@sha256:.*||') cpus=$cs"
  done | sort -k1,1nr
}

log "watchdog started: stop one below ${STOP_ONE_GB} GB available, stop all below ${STOP_ALL_GB} GB"
while true; do
  A=$(avail_gb)
  if [ "$A" -lt "$STOP_ALL_GB" ]; then
    L=$(ours)
    if [ -n "$L" ]; then
      log "CRITICAL: ${A} GB available (< ${STOP_ALL_GB}); stopping ALL our containers:"
      echo "$L" | while read mem id rest; do log "  stop $id $rest ($((mem/1073741824)) GB)"; done
      docker stop -t 10 $(echo "$L" | awk '{print $2}') >/dev/null
      log "  done; available now $(avail_gb) GB"
    fi
    sleep 60
  elif [ "$A" -lt "$STOP_ONE_GB" ]; then
    L=$(ours | head -1)
    if [ -n "$L" ]; then
      read mem id rest <<< "$L"
      log "LOW: ${A} GB available (< ${STOP_ONE_GB}); stopping our largest container $id $rest ($((mem/1073741824)) GB)"
      docker stop -t 10 $id >/dev/null
      sleep 60
      log "  available now $(avail_gb) GB"
    else
      sleep 30
    fi
  else
    sleep 30
  fi
done
