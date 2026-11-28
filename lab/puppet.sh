#!/usr/bin/env bash
# Run any puppet/facter command in a throwaway container with the repo mounted at /lab.
# Handy for single-file experiments and tooling:
#   lab/puppet.sh puppet apply /lab/examples/01-resources.pp
#   lab/puppet.sh puppet parser validate /lab/control-repo/site-modules
#   lab/puppet.sh facter os
#   lab/puppet.sh puppet resource user root
#   lab/puppet.sh puppet describe file      # built-in docs for a resource type
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
docker run --rm -i $([[ -t 0 ]] && echo -t) \
  -v "$ROOT":/lab -w /lab \
  -e PATH=/opt/puppetlabs/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  --entrypoint "" ghcr.io/openvoxproject/openvoxagent:latest "$@"
