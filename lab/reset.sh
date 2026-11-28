#!/usr/bin/env bash
# Remove all node containers created by apply.sh (start from a clean machine).
docker ps -aq --filter name=puppet-node- | xargs -r docker rm -f
