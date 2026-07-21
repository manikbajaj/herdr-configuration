# planview — render the most recent plan file with glow.
# Checks local .planning/ first, falls back to global ~/.claude/plans/.
planview() {
  local local_dir="${1:-.planning}"
  local global_dir="$HOME/.claude/plans"
  local file=""
  local source_label=""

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
    return 1
  fi

  echo "Showing: $file   [$source_label]"
  echo "---"
  glow "$file"
}

# herdr-agents — pretty-print `herdr agent list` (raw JSON by default).
# Requires: jq
herdr-agents() {
  herdr agent list | jq -r '.result.agents[] | "\(.name // .agent)  [\(.agent_status)]  \(.pane_id)  \(.cwd)"'
}
