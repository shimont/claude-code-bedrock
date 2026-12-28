#!/usr/bin/env bash
# preflight.sh: is this machine ready for Opus 5.6 on Amazon Bedrock?
# Read-only. It calls: sts get-caller-identity, service-quotas get-service-quota,
# bedrock get-account-data-retention. It changes nothing.
# Usage: ./preflight.sh [REGION ...]     default: us-east-1 us-west-2
# Exit code: 0 = no NO rows, 1 = at least one NO, 2 = not signed in
set -uo pipefail
export AWS_PAGER="" LC_ALL=C AWS_PROFILE="${AWS_PROFILE:-claude-dev}"
if [ "$#" -gt 0 ]; then regions=("$@"); else regions=(us-east-1 us-west-2); fi
quota_code=L-F3DA8C84    # tokens per minute, Opus 5.6, us. profile (AWS's Bedrock quota list)
folder=/etc/claude-code; if [ "$(uname)" = Darwin ]; then folder="/Library/Application Support/ClaudeCode"; fi
settings="${SETTINGS_FILE:-$folder/managed-settings.json}"
err="$(mktemp)"; trap 'rm -f "$err"' EXIT
bad=0

mask() { sed -E 's/[0-9]{12}/************/g'; }
row()  {                                  # OK rows are green, all other rows are red
  local color=31; if [ "$4" = OK ]; then color=32; else bad=1; fi
  if [ -t 1 ]; then printf '\033[%sm' "$color"; fi
  printf '%-10s %-10s %-34s %s' "$1" "$2" "$3" "$4"
  if [ -t 1 ]; then printf '\033[0m'; fi; echo
}
why()  { grep -v '^[[:space:]]*$' "$err" | head -n 1 | mask |
  sed -E 's/^aws: \[ERROR\]: //; s/^An error occurred \(([A-Za-z]+)\).*/\1/' | cut -c1-34; }

# 1. Who am I?
if ! arn="$(aws sts get-caller-identity --region "${regions[0]}" \
      --query Arn --output text 2>"$err")"; then
  echo "Not signed in: $(why)"; exit 2
fi
case "$arn" in
  *:assumed-role/*) role="${arn#*:assumed-role/}"; row role "" "${role%%/*}" OK ;;
  *)                row role "" "not a role" NO ;;
esac

for region in "${regions[@]}"; do
  # 2. Tokens per minute. One quota by its code: listing them all takes minutes.
  if quota="$(aws service-quotas get-service-quota --service-code bedrock \
        --quota-code "$quota_code" --region "$region" \
        --query Quota.Value --output text 2>"$err")"; then
    if ! [[ "$quota" =~ ^[0-9] ]]; then
      row "$region" quota "no value listed, check console" "??"
    elif awk -v q="$quota" 'BEGIN { exit !(q > 0) }'; then
      row "$region" quota "$(printf '%.0f' "$quota" | sed -E ':a;s/^([0-9]+)([0-9]{3})/\1,\2/;ta') tokens/min" OK
    else
      row "$region" quota "0 tokens/min" NO
    fi
  else
    row "$region" quota "$(why)" "??"
  fi

  # 3. Data retention mode of the account in this Region
  if mode="$(aws bedrock get-account-data-retention --region "$region" \
        --query mode --output text 2>"$err")"; then
    case "$mode" in
      aws_review|provider_data_share) row "$region" retention "$mode" OK ;;
      *)                              row "$region" retention "$mode" NO ;;
    esac
  else
    row "$region" retention "$(why)" "??"
  fi
done

# 4. Which models does the team file pin?
for name in OPUS SONNET; do
  pin="$(jq -r ".env.ANTHROPIC_DEFAULT_${name}_MODEL // empty" "$settings" 2>/dev/null)"
  if [ -n "$pin" ]; then row laptop pin "${pin#us.anthropic.}" OK
  else row laptop pin "no $name pin" NO; fi
done
exit "$bad"
