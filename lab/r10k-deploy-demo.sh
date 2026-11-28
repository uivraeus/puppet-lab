#!/usr/bin/env bash
# Demonstrates the core r10k idea: every git BRANCH of the control repo
# becomes a Puppet ENVIRONMENT directory, each with its own Puppetfile modules.
#
# What it does (all under lab/.work/, which is git-ignored):
#   1. creates a bare git repo  "control-repo.git"   (stands in for GitHub/GitLab)
#   2. pushes ./control-repo to branch 'production'
#   3. creates branch 'feature_new_motd' with a changed Hiera value
#      and a different stdlib version in its Puppetfile
#   4. runs:  r10k deploy environment --modules --verbose
#   5. shows the resulting environments/ tree
#
# Then try it:   lab/r10k-deploy-demo.sh
set -euo pipefail
LAB="$(cd "$(dirname "$0")" && pwd)"
WORK="$LAB/.work"
rm -rf "$WORK" && mkdir -p "$WORK/environments" "$WORK/cache"

# 1+2: a "remote" control repo with a production branch
git init -q --bare "$WORK/control-repo.git"
git init -q -b production "$WORK/clone"
cp -r "$LAB/../control-repo/." "$WORK/clone/"
rm -rf "$WORK/clone/modules"
git -C "$WORK/clone" add -A
git -C "$WORK/clone" -c user.name=lab -c user.email=lab@example.com commit -qm "production"

# 3: a feature branch with a change
git -C "$WORK/clone" checkout -qb feature_new_motd
sed -i 's/^profile::base::motd_message:.*/profile::base::motd_message: "Testing a new MOTD on a feature branch"/' "$WORK/clone/data/common.yaml"
sed -i "s/^mod 'puppetlabs-stdlib',.*/mod 'puppetlabs-stdlib', '9.7.0'   # testing an older version here/" "$WORK/clone/Puppetfile"
git -C "$WORK/clone" -c user.name=lab -c user.email=lab@example.com commit -qam "try new motd"
git -C "$WORK/clone" push -q --all "$WORK/control-repo.git"

# r10k's own config: where the control repo lives, where to deploy to
cat > "$WORK/r10k.yaml" <<YAML
---
cachedir: /work/cache
sources:
  lab:                                # a name for this source
    remote: /work/control-repo.git    # normally git@github.com:org/control-repo.git
    basedir: /work/environments       # normally /etc/puppetlabs/code/environments
    invalid_branches: correct         # 'feature-x' would become env 'feature_x'
YAML

# 4: deploy all branches (-m / --modules also processes each Puppetfile)
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$WORK":/work --entrypoint r10k ghcr.io/voxpupuli/r10k:latest \
  deploy environment --modules --verbose --config /work/r10k.yaml

# 5: show the result
echo; echo "== Environments deployed (one per branch):"
ls -1 "$WORK/environments"
echo; echo "== stdlib version per environment:"
for env in "$WORK"/environments/*; do
  printf '  %-20s %s\n' "$(basename "$env")" \
    "$(grep -m1 '"version"' "$env/modules/stdlib/metadata.json")"
done
echo; echo "== motd_message per environment:"
grep -H motd_message "$WORK"/environments/*/data/common.yaml | sed "s|$WORK/environments/||"
