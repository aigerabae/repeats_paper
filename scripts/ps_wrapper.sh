#!/bin/bash
# Workaround for Earl Grey 7.4.x TEstrainer memory_guard.py in BusyBox-based images (BioContainers, and the
# developer's image, which is built on top of it). memory_guard runs `ps -A -o pgid= -o rss=` and expects RSS
# as a plain number of KiB; BusyBox ps prints large values with a unit (e.g. "28m"), which crashes it
# ("invalid literal for int() with base 10: '28m'").
# This wrapper answers exactly that call from /proc (process group from /proc/<pid>/stat, VmRSS in KiB from
# /proc/<pid>/status, the same unit procps ps uses) and passes every other call to BusyBox ps unchanged.
# Mounted read-only at /usr/local/bin/ps, which comes before /usr/bin in PATH.
if [ "$*" = "-A -o pgid= -o rss=" ]; then
  for d in /proc/[0-9]*; do
    stat=$(cat "$d/stat" 2>/dev/null) || continue
    rest=${stat##*) }                      # fields after "(comm) ": state ppid pgrp ...
    set -- $rest
    pgid=$3
    rss=$(awk '/^VmRSS:/{print $2; exit}' "$d/status" 2>/dev/null)
    echo "$pgid ${rss:-0}"
  done
else
  exec /usr/bin/ps "$@"
fi
