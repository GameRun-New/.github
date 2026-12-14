#!/usr/bin/env bash
# Point every repo's CI at the office runners, or at GitHub-hosted ones while the whole office PC is offline.
# Workflows read the organization variable CI_RUNNER: runs-on: ${{ fromJSON(vars.CI_RUNNER || '["self-hosted","office"]') }}
# Needs GH_TOKEN with the organization permissions "Self-hosted runners: read" and "Variables: read and write".
# Any API error stops the script and leaves the setting as it is. DRY_RUN=1 only prints the decision.
set -euo pipefail
ORG=${ORG:-GameRun-New}
OFFICE='["self-hosted","office"]'
GITHUB='["ubuntu-24.04"]' # pinned: the CI helpers use this image's PostgreSQL 16

online() { gh api "orgs/$ORG/actions/runners?per_page=100" --jq '[.runners[] | select(.status == "online" and any(.labels[]; .name == "office"))] | length'; }

n=$(online)
# A restart of the PC takes a moment: switch only when two checks, a minute apart, both see nothing online.
if [ "$n" -eq 0 ]; then sleep "${RECHECK_SECONDS:-60}"; n=$(online); fi
if [ "$n" -gt 0 ]; then want=$OFFICE; else want=$GITHUB; fi

have=$(gh api "orgs/$ORG/actions/variables?per_page=30" --jq '.variables[] | select(.name == "CI_RUNNER") | .value')
echo "office runners online: $n; CI_RUNNER is ${have:-unset}, should be $want"
if [ "${have:-$OFFICE}" = "$want" ] || [ -n "${DRY_RUN:-}" ]; then exit 0; fi
gh variable set CI_RUNNER --org "$ORG" --visibility all --body "$want"
echo "::warning::CI moved to $want"
