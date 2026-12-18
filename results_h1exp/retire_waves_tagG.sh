#!/bin/bash
# retire_waves_tagG.sh -- move the tag G outputs of the later-wave scripts aside before waves B-D run on tag K (2026-10-26).
# R6_spectra/run.sh and I3_dump/run.sh skip a directory that already holds a submitted job (SKIP_SUBMITTED=1 in table.sh and
# waveD.sh), so the tag G runs of 2026-10-05/06 under the same names would make the tag K jobs be skipped silently.
#   R6_spectra/g<gamma>        -> R6_spectra/g<gamma>_tagG   (the tag G pilot: T4's 1e-2 column on albmap_75)
#   I3_dump/{map,itNN}         -> I3_dump/tagG/              (the tag G field dumps on albmap_75)
# R4_area/albmap75* keep their names (tag K's R4c writes albmap40*).  Idempotent; run on the laptop (the synced copies) AND
# on TACC (the originals), from any directory:   bash $WORK/lgpsf-antarctica/results_h1exp/retire_waves_tagG.sh
# Pattern: retire_tagJ.sh.  A directory with an identical retired twin (a re-sync) is removed; differing twins warn.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
retire () {   # retire <dir> <target>
  local d="$HERE/$1" t="$HERE/$2"
  if [ -d "$d" ] && [ ! -e "$t" ]; then mkdir -p "$(dirname "$t")"; mv "$d" "$t"; echo "retired $1 -> $2"
  elif [ -d "$d" ] && [ -d "$t" ]; then
    if diff -rq "$d" "$t" >/dev/null 2>&1; then rm -rf "$d"; echo "already retired: $2 (an identical re-synced copy of $1 removed)"
    else echo "WARNING: both $1 and $2 exist and DIFFER -- left as they are, reconcile by hand:"; diff -rq "$d" "$t" | head -5; fi
  elif [ -d "$t" ]; then echo "already retired: $2"
  else echo "absent: $1"; fi
}
for d in "$HERE"/R6_spectra/g*; do
  [ -d "$d" ] || continue; b=$(basename "$d"); case "$b" in *_tag?) continue;; esac
  retire "R6_spectra/$b" "R6_spectra/${b}_tagG"
done
for d in "$HERE"/I3_dump/map "$HERE"/I3_dump/it[0-9]*; do
  [ -d "$d" ] || continue; b=$(basename "$d"); retire "I3_dump/$b" "I3_dump/tagG/$b"
done
echo "=== must be absent before waves B-D on tag K:"
ls -d "$HERE"/R6_spectra/g[0-9]* "$HERE"/I3_dump/map "$HERE"/I3_dump/it[0-9]* 2>/dev/null | grep -v "_tag" | sed "s|$HERE/|  |" || true
