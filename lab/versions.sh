#!/usr/bin/env bash
# Compare Puppet major versions side by side:
#   7  = Puppet 7.34.0   (last open-source Puppet 7, Ruby 2.7)
#   8  = Puppet 8.10.0   (last open-source Puppet 8, Ruby 3.2)
#   9  = OpenVox 9.5.0   (community fork, Ruby 4.0)
#   all = run on 7, 8 and 9 in turn
#
# Usage:
#   lab/versions.sh <7|8|9|all> <command...>
#       Run any command in a throwaway container, repo mounted at /lab (cwd).
#       lab/versions.sh all puppet apply examples/legacy/01-puppet7-style.pp
#       lab/versions.sh 8 puppet apply --include_legacy_facts --no-strict_variables examples/legacy/01-puppet7-style.pp
#
#   lab/versions.sh <7|8|9|all> control-repo <role> [--modules=current|puppet7] [puppet args]
#       Compile + noop-apply control-repo/ for node web01.example.com with that role.
#       --modules=current  modules from control-repo/Puppetfile  (default; lab/r10k.sh)
#       --modules=puppet7  modules from lab/versions/Puppetfile.puppet7
#
# Images are built from RubyGems on first use (lab/versions/Dockerfile).
# They are NOT how Puppet is installed on real nodes (use the OS packages for that),
# but the language, compiler and Hiera behave the same.
set -euo pipefail
LAB="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(dirname "$LAB")"

build() {  # build <major>
  local ruby gem ver pins
  case $1 in
    7) ruby=2.7 gem=puppet  ver=7.34.0 pins="multi_json:1.15.0";;
    8) ruby=3.2 gem=puppet  ver=8.10.0 pins="";;
    9) ruby=4.0 gem=openvox ver=9.5.0  pins="";;
    *) echo "unknown version $1 (use 7, 8, 9 or all)" >&2; exit 1;;
  esac
  docker image inspect "puppet-lab-versions:$1" >/dev/null 2>&1 && return
  echo ">> building puppet-lab-versions:$1 ($gem $ver on Ruby $ruby), one-time" >&2
  docker build -q -t "puppet-lab-versions:$1" --build-arg RUBY=$ruby \
    --build-arg GEM=$gem --build-arg VERSION=$ver --build-arg PIN_GEMS="$pins" "$LAB/versions" >/dev/null
}

modules_dir() {  # modules_dir current|puppet7
  case $1 in
    current) [[ -d "$ROOT/control-repo/modules/stdlib" ]] || "$LAB/r10k.sh" >&2
             echo "$ROOT/control-repo/modules";;
    puppet7) local d="$LAB/.work/modules-puppet7"
             if [[ ! -d "$d/stdlib" ]]; then
               mkdir -p "$d"
               docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp \
                 -v "$LAB/versions":/in:ro -v "$d":/out --entrypoint r10k ghcr.io/voxpupuli/r10k:latest \
                 puppetfile install --puppetfile /in/Puppetfile.puppet7 --moduledir /out >&2
             fi
             echo "$d";;
    *) echo "unknown --modules=$1" >&2; exit 1;;
  esac
}

run_one() {  # run_one <major> <args...>
  local v=$1; shift; build "$v"
  local -a mounts=(-v "$ROOT":/lab -w /lab) envs=()
  if [[ ${1:-} == control-repo ]]; then
    shift; local role=${1:?role required}; shift
    local mods=current
    if [[ ${1:-} == --modules=* ]]; then mods=${1#--modules=}; shift; fi
    local env=/etc/puppetlabs/code/environments/production
    mounts+=(-v "$ROOT/control-repo":$env:ro -v "$(modules_dir "$mods")":$env/modules:ro)
    envs=(-e "FACTER_role=$role")
    set -- puppet apply --noop --environment production --certname web01.example.com "$@" $env/manifests
  fi
  docker run --rm "${mounts[@]}" "${envs[@]}" --hostname web01.example.com "puppet-lab-versions:$v" "$@"
}

V=${1:?usage: versions.sh <7|8|9|all> <command...>}; shift
if [[ $V == all ]]; then
  for v in 7 8 9; do
    echo; echo "################ $( [[ $v == 9 ]] && echo OpenVox || echo Puppet ) $v ################"
    run_one "$v" "$@" || echo ">> exit code $?"
  done
else
  run_one "$V" "$@"
fi
