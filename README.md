# puppet-lab

A hands-on lab for learning how to **use** Puppet: the language, how code and data
are organised, conventions, and Puppetfile/r10k. It skips server and agent
infrastructure. Everything runs in Docker with the free, community-maintained
**OpenVox 8** (a drop-in replacement for open-source Puppet 8) and **r10k**.

## Quick start

```bash
lab/r10k.sh                                   # install modules from control-repo/Puppetfile
lab/apply.sh web01.example.com webserver      # "a web server node" (container) gets role::webserver
lab/apply.sh web01.example.com webserver      # run again → "exit 0: in sync" (idempotency)
lab/shell.sh web01.example.com                # look around: cat /etc/motd, curl localhost:8080 ...
```

Change something by hand in the container (`echo x > /etc/motd`), then run
`lab/apply.sh web01.example.com webserver --noop` to see Puppet detect the drift.
Run it without `--noop` to fix it.

## Better start - the learning path

```mermaid
flowchart LR
  D1["1. How Puppet works<br/>mental model"] --> D2["2. Language<br/>examples/01-04"]
  D2 --> D3["3. Classes & modules<br/>examples/05"]
  D3 --> D4["4. Hiera<br/>control-repo/data"]
  D4 --> D5["5. Roles & profiles<br/>control-repo/site-modules"]
  D5 --> D6["6. Control repo,<br/>Puppetfile & r10k"]
  D6 --> D7["7. Conventions &<br/>reading real code"]
  D7 --> D8["8. Versions in the wild<br/>7 vs 8 vs 9"]
```

| # | Doc | Hands-on |
|---|---|---|
| 1 | [How Puppet works](docs/01-how-puppet-works.md): declarative model, catalog, facts, Puppet vs OpenVox | `lab/puppet.sh facter os`, `puppet resource` |
| 2 | [The language](docs/02-language.md): resources, ordering, variables, types, conditionals, iteration, templates | [examples/01–04](examples/) |
| 3 | [Classes, defined types & modules](docs/03-classes-and-modules.md): module layout, autoloading, include vs resource-like | [examples/05](examples/05-classes-and-defined-types.pp) |
| 4 | [Hiera](docs/04-hiera.md): hierarchy, automatic parameter lookup, merge strategies, `--explain` | [control-repo/data](control-repo/data/) |
| 5 | [Roles & profiles](docs/05-roles-and-profiles.md): the standard pattern, and where a change goes | [control-repo/site-modules](control-repo/site-modules/) |
| 6 | [Control repo, Puppetfile & r10k](docs/06-control-repo-r10k.md): branches = environments, pinning, gotchas | [Puppetfile](control-repo/Puppetfile), `lab/r10k-deploy-demo.sh` |
| 7 | [Conventions & reading real code](docs/07-conventions-and-reading-code.md): style, legacy patterns, common errors, cheat sheet | |
| 8 | [Versions in the wild](docs/08-versions-in-the-wild.md): Puppet 7 / 8 / 9 and OpenVox, what breaks, how to tell which you're on | `lab/versions.sh`, [examples/legacy](examples/legacy/) |

Each doc ends with exercises.

## Repo layout

```text
.
├── docs/                    the guide (read in order)
├── examples/                standalone single-file manifests for language basics
│   └── legacy/              Puppet 7-era code vs modern, for doc 8
├── control-repo/            a realistic, working control repo
│   ├── Puppetfile           external modules + versions (r10k reads this)
│   ├── environment.conf     modulepath
│   ├── hiera.yaml           data hierarchy
│   ├── data/                Hiera data: common → os → role → node
│   ├── manifests/site.pp    node classification (picks the role)
│   ├── site-modules/
│   │   ├── role/            role::base, role::webserver, role::devbox
│   │   └── profile/         profile::base, profile::webserver, profile::devtools
│   └── modules/             (git-ignored) filled by lab/r10k.sh
└── lab/                     Docker helper scripts
    └── versions/            Dockerfile + Puppet 7-era Puppetfile for lab/versions.sh
```

## Lab scripts

| Script | Does |
|---|---|
| `lab/r10k.sh` | `r10k puppetfile install` for `control-repo/` (in the `ghcr.io/voxpupuli/r10k` image) |
| `lab/apply.sh <node> [role] [puppet args]` | `puppet apply` the control repo in a persistent "node" container. Roles: `base` (default), `webserver`, `devbox`. Extra args: `--noop`, `--debug`, `--evaltrace`... |
| `lab/shell.sh <node> [cmd]` | shell/command inside that node container |
| `lab/puppet.sh <cmd...>` | any command in a throwaway OpenVox container with the repo at `/lab` (`puppet apply /lab/examples/...`, `facter`, `puppet describe`, `bash`) |
| `lab/r10k-deploy-demo.sh` | simulates git branches → environments with `r10k deploy environment --modules` |
| `lab/versions.sh <7\|8\|9\|all> <cmd>` | run a command on Puppet 7.34 / Puppet 8.10 / OpenVox 9.5 (images built from gems on first use); `... control-repo <role>` compiles the control repo on that version |
| `lab/reset.sh` | delete all node containers |

The three nodes the docs use: `web01.example.com` (webserver), `dev01.example.com` (devbox), `base01.example.com` (base).

## How the lab maps to a real setup

| In this lab | In production |
|---|---|
| `puppet apply` in a container | `puppet agent` on each node, catalogs compiled by a Puppet server |
| `control-repo/` mounted as environment `production` | r10k deploys each control-repo branch to `/etc/puppetlabs/code/environments/<branch>` |
| role from `FACTER_role=...` | role from a trusted fact in the node's certificate (`pp_role`), or from Hiera |
| `--certname web01.example.com` | the node's certificate name |

Everything you write in `control-repo/` works unchanged in a real setup.
