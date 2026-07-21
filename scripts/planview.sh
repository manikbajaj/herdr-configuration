#!/bin/bash
local_dir="${1:-.planning}"
global_dir="$HOME/.claude/plans"

file=""
source_label=""

if [[ -d "$local_dir" ]]; then
  file=$(ls -t "$local_dir"/*.md 2>/dev/null | head -1)
  [[ -n "$file" ]] && source_label="local ($local_dir)"
fi

if [[ -z "$file" ]]; then
  file=$(ls -t "$global_dir"/*.md 2>/dev/null | head -1)
  [[ -n "$file" ]] && source_label="global (~/.claude/plans)"
fi

if [[ -z "$file" ]]; then
  echo "No plan files found locally or globally."
  read -p "Press enter to close..."
  exit 1
fi

echo "Showing: $file   [$source_label]"
echo "---"
glow "$file"
read -p "Press enter to close..."
