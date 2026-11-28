#!/usr/bin/env bash
# Install the modules listed in control-repo/Puppetfile into control-repo/modules
# using the community r10k container image. Extra args are passed to r10k.
set -euo pipefail
cd "$(dirname "$0")/../control-repo"
docker run --rm \
  --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$PWD":/repo -w /repo \
  --entrypoint r10k \
  ghcr.io/voxpupuli/r10k:latest \
  puppetfile install --verbose "$@"
