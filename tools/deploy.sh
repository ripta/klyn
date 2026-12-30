#!/usr/bin/env bash
#
# Sync public/ to the assets bucket, and record it as a GitHub deployment.
# Runs in Cloud Build, from the repo root. Needs APP_ID, APP_KEY_SECRET,
# COMMIT_SHA, and LOG_URL.
#
# A GitHub failure only warns. It must not stop the site from deploying.

set -euo pipefail

api=${GITHUB_API:-https://api.github.com}
owner=ripta
repo=klyn
bucket=gs://assets-05.object.dc-04.armada.routed.cloud/
site=https://r8y.page/

b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
# Quiet, because curl has already reported a failed request.
# The Cloud SDK image has perl, but no jq or python3.
field() { perl -MJSON::PP -e 'print decode_json(join "", <STDIN>)->{$ARGV[0]} // exit 1' "$1" 2>/dev/null; }

# request TOKEN METHOD PATH [JSON]
request() {
  curl -sSf --max-time 20 -X "$2" "$api$3" \
    -H "Authorization: Bearer $1" \
    -H 'Accept: application/vnd.github+json' \
    ${4:+-d "$4"}
}

# Prints a token that can only write deployments, and only on this repo.
mint_token() {
  local key now unsigned sig jwt install
  key=$(gcloud secrets versions access "$APP_KEY_SECRET") || return
  now=$(date +%s)
  unsigned=$(printf '{"alg":"RS256","typ":"JWT"}' | b64url)
  unsigned+=.$(printf '{"iat":%d,"exp":%d,"iss":"%s"}' "$((now - 60))" "$((now + 540))" "$APP_ID" | b64url)
  sig=$(printf '%s' "$unsigned" | openssl dgst -sha256 -sign <(printf '%s\n' "$key") | b64url) || return
  jwt=$unsigned.$sig
  install=$(request "$jwt" GET "/repos/$owner/$repo/installation" | field id) || return
  request "$jwt" POST "/app/installations/$install/access_tokens" \
    "{\"repositories\":[\"$repo\"],\"permissions\":{\"deployments\":\"write\"}}" | field token
}

# required_contexts is empty because this build's own check is still pending.
create_deployment() {
  request "$token" POST "/repos/$owner/$repo/deployments" \
    "{\"ref\":\"$COMMIT_SHA\",\"environment\":\"production\",\"auto_merge\":false,\"required_contexts\":[]}" | field id
}

set_status() {
  [[ -n "$deployment" ]] || return 0
  request "$token" POST "/repos/$owner/$repo/deployments/$deployment/statuses" \
    "{\"state\":\"$1\",\"log_url\":\"$LOG_URL\",\"environment_url\":\"$site\"}" >/dev/null ||
    echo "WARNING: could not set the GitHub deployment to $1" >&2
}

deployment=
if token=$(mint_token) && deployment=$(create_deployment); then
  echo "Created GitHub deployment $deployment"
else
  deployment=
  echo "WARNING: could not create a GitHub deployment; deploying anyway" >&2
fi

set_status in_progress
if gcloud storage rsync --checksums-only --recursive public "$bucket"; then
  set_status success
else
  set_status failure
  exit 1
fi
