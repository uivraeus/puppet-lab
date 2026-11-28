#!/usr/bin/env bash
# Open a shell (or run a command) inside a node container created by apply.sh.
#   lab/shell.sh web01.example.com
#   lab/shell.sh web01.example.com cat /etc/motd
set -euo pipefail
NODE=${1:?usage: shell.sh <node-name> [command...]}; shift
NAME="puppet-node-${NODE//./-}"
if [[ $# -eq 0 ]]; then set -- bash; fi
docker exec -it -e PATH=/opt/puppetlabs/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "$NAME" "$@"
