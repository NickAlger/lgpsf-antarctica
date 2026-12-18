#!/usr/bin/env bash
# Fetch tarballs of the dataset in the Texas Data Repository (a Dataverse), check them against its SHA256SUMS, and unpack
# them in the repository root (each holds complete folders under results_h1exp/; tools/build_archive.py made them).
# Called by `make data`.
#
#   tools/fetch_data.sh GROUP ...          e.g. figures; or all
#
# DATA_DOI        the dataset's DOI (the Makefile sets it); the file list comes from the Dataverse API of DATA_SERVER
#                 (default https://dataverse.tdl.org), each file from its access API
# DATA_FROM       a folder that already holds the dataset's files: they are read from there instead of downloaded.
#                 The repository's web front end may refuse scripted downloads without a login (as of 2026-12-18 it does):
#                 then download the files from the dataset's page in a browser and use DATA_FROM; the script says so.
# DATA_TOKEN_FILE a file holding your own Dataverse API token (optional): requests are then made as you
# DATA_CACHE      where downloads are kept (default build/data); a file already there with the right checksum is
#                 not downloaded again
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
CACHE=${DATA_CACHE:-$ROOT/build/data}
SERVER=${DATA_SERVER:-https://dataverse.tdl.org}
ALL="figures inputs restart-banks fitdumps-R4-repeat fitdumps-R9 fitdumps-R11 impulses-I7-part1 impulses-I7-part2 f5-iterates"
groups=${*:?usage: fetch_data.sh GROUP ... (or all)}
[ "$groups" = all ] && groups=$ALL

AUTH=()
if [ -n "${DATA_TOKEN_FILE:-}" ]; then
  HDR=$(mktemp); trap 'rm -f "$HDR"' EXIT; chmod 600 "$HDR"; printf 'X-Dataverse-key: %s\n' "$(cat "$DATA_TOKEN_FILE")" > "$HDR"
  AUTH=(-H "@$HDR")
fi

refused() {                     # the instructions for a browser download, then stop
  cat >&2 <<EOF
fetch_data: the repository refused the download ($1).  Its web front end may not allow scripted downloads without a
login.  Download these files from https://doi.org/${DATA_DOI#doi:} in a browser, into one folder:
    SHA256SUMS $(for g in $groups; do printf '%s.tar.gz ' "$g"; done)
then run:  make data DATA_FROM=<that folder>      (or set DATA_TOKEN_FILE to a file with your own Dataverse API token)
EOF
  exit 1
}

file_id() {                     # file_id NAME: the file's id in the published dataset
  [ -f "$CACHE/files.json" ] || curl --fail --silent --location --retry 3 "${AUTH[@]}" --output "$CACHE/files.json" \
    "$SERVER/api/datasets/:persistentId/versions/:latest-published/files?persistentId=$DATA_DOI" || refused "the file list"
  python3 -c 'import json, sys
for f in json.load(open(sys.argv[1]))["data"]:
    if f["dataFile"]["filename"] == sys.argv[2]: print(f["dataFile"]["id"]); break
else: sys.exit("fetch_data: %s is not in the dataset" % sys.argv[2])' "$CACHE/files.json" "$1"
}

get() {                         # get NAME: the file's path, downloaded into the cache if needed
  if [ -n "${DATA_FROM:-}" ]; then echo "$DATA_FROM/$1"; return; fi
  [ -n "${DATA_DOI:-}" ] || { echo "fetch_data: DATA_DOI is not set" >&2; exit 1; }
  mkdir -p "$CACHE"
  if [ ! -f "$CACHE/$1" ] || ! (cd "$CACHE" && grep " $1\$" SHA256SUMS 2>/dev/null | sha256sum --check --status); then
    echo "downloading $1" >&2
    id=$(file_id "$1") || exit 1
    curl --fail --location --retry 3 "${AUTH[@]}" --output "$CACHE/$1" "$SERVER/api/access/datafile/$id" >&2 || refused "$1"
  fi
  echo "$CACHE/$1"
}

[ -z "${DATA_FROM:-}" ] && mkdir -p "$CACHE" && rm -f "$CACHE/files.json"     # a fresh file list on every run
sums=$(get SHA256SUMS)
for g in $groups; do
  t=$(get "$g.tar.gz")
  want=$(grep " $g.tar.gz\$" "$sums" | cut -d' ' -f1)
  [ -n "$want" ] || { echo "fetch_data: $g.tar.gz is not in SHA256SUMS" >&2; exit 1; }
  echo "checking $g.tar.gz"
  have=$(sha256sum < "$t" | cut -d' ' -f1)
  [ "$have" = "$want" ] || { echo "fetch_data: $g.tar.gz: checksum mismatch (have $have, want $want)" >&2; exit 1; }
  echo "unpacking $g.tar.gz"
  tar --extract --gzip --no-same-owner --file "$t" -C "$ROOT"
done
echo "fetch_data: done ($groups)"
