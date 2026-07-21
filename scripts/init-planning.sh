#!/bin/bash
mkdir -p .planning
mkdir -p .claude
if [[ -f .claude/settings.json ]]; then
  echo "⚠️  .claude/settings.json already exists — add \"plansDirectory\": \".planning\" to it manually."
else
  echo '{
  "plansDirectory": ".planning"
}' > .claude/settings.json
  echo "Created .claude/settings.json with plansDirectory set."
fi
