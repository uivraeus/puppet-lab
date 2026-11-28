#!/usr/bin/env bash
# Run `puppet apply` for the control repo inside a long-lived "node" container.
#
#   lab/apply.sh <node-name> [role] [extra puppet args...]
#
# Examples:
#   lab/apply.sh web01.example.com webserver          # apply role::webserver
#   lab/apply.sh web01.example.com webserver --noop   # dry run: show what WOULD change
#   lab/apply.sh dev01.example.com devbox --debug
#   lab/apply.sh base01.example.com                   # no role -> role::base
#
# The container keeps running between runs (named puppet-node-<node-name>), so a
# second run should report no changes (idempotency), and manual changes inside
# it (lab/shell.sh <node>) get reverted on the next run.
set -euo pipefail
IMAGE=ghcr.io/openvoxproject/openvoxagent:latest
NODE=${1:?usage: apply.sh <node-name> [role] [puppet args...]}; shift
ROLE=""
if [[ $# -gt 0 && $1 != -* ]]; then ROLE=$1; shift; fi
NAME="puppet-node-${NODE//./-}"
REPO="$(cd "$(dirname "$0")/../control-repo" && pwd)"

[[ -d "$REPO/modules/stdlib" ]] || "$(dirname "$0")/r10k.sh"

if ! docker container inspect "$NAME" >/dev/null 2>&1; then
  echo ">> creating node container $NAME"
  docker run -d --name "$NAME" --hostname "$NODE" \
    -v "$REPO":/etc/puppetlabs/code/environments/production:ro \
    -p 0:80 -p 0:8080 \
    --entrypoint sleep "$IMAGE" infinity >/dev/null
  docker exec "$NAME" sh -c 'apt-get update -qq >/dev/null'   # so the package provider can install
fi

# FACTER_<name>=value injects an extra (external) fact named <name>.
ENV_ARGS=(); [[ -n $ROLE ]] && ENV_ARGS=(-e "FACTER_role=$ROLE")
docker exec "${ENV_ARGS[@]}" "$NAME" \
  /opt/puppetlabs/bin/puppet apply \
    --environment production \
    --certname "$NODE" \
    --detailed-exitcodes \
    "$@" \
    /etc/puppetlabs/code/environments/production/manifests \
  && rc=0 || rc=$?

# --detailed-exitcodes: 0 = no changes, 2 = changes applied, 4 = failures, 6 = changes + failures
case $rc in
  0) if [[ " $* " == *" --noop "* ]]; then
       echo ">> exit 0 (noop run: look for '(noop)' lines above to see what WOULD change)"
     else
       echo ">> exit 0: in sync, nothing to change"
     fi;;
  2) echo ">> exit 2: changes were applied";;
  *) echo ">> exit $rc: there were failures"; exit $rc;;
esac
