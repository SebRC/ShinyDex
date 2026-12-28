#!/bin/bash
set -euo pipefail

destination="$1"
base="https://raw.githubusercontent.com/kwsch/PKHeX/master/PKHeX.Core/Resources/byte/personal"

mkdir -p "$destination"
for table in rs e fr lg dp pt hgss bw b2w2 xy ao sm uu swsh bdsp sv; do
    curl -sfL "$base/personal_$table" -o "$destination/personal_$table"
done
