# 6. Control repo, Puppetfile & r10k

## The problem r10k solves

Your Puppet code is a mix of **your own** code (roles, profiles, Hiera data) and
**other people's** modules (stdlib, nginx, ...). You want to:

- version all of it in git,
- pin exact versions of third-party modules,
- test changes in isolation before they hit production,
- deploy it to the Puppet server(s) with one command.

The answer is the **control repo**, a **Puppetfile**, and **r10k**.

## The control repo

One git repository. **Each branch is one Puppet environment.**

```text
control-repo/                 (this repo: ../control-repo)
├── Puppetfile                ← which external modules, which versions
├── environment.conf          ← modulepath for this environment
├── hiera.yaml                ← environment-level Hiera hierarchy
├── data/                     ← Hiera data (YAML)
├── manifests/
│   └── site.pp               ← entry point: node classification
├── site-modules/             ← YOUR modules: role, profile, (in-house)
│   ├── role/
│   └── profile/
└── modules/                  ← (git-ignored) r10k installs Puppetfile modules here
```

Naming varies: `site/` instead of `site-modules/`, `hieradata/` instead of `data/`.
You'll always find the actual names in `environment.conf` and `hiera.yaml`.

## Branches → environments

```mermaid
flowchart LR
  subgraph git["control-repo (git)"]
    B1["branch: production"]
    B2["branch: development"]
    B3["branch: feature_new_motd"]
  end
  R(("r10k deploy<br/>environment<br/>--modules"))
  subgraph srv["Puppet server: /etc/puppetlabs/code/environments/"]
    E1["production/<br/>+ modules/ from its Puppetfile"]
    E2["development/<br/>+ modules/ from its Puppetfile"]
    E3["feature_new_motd/<br/>+ modules/ from its Puppetfile"]
  end
  B1 --> R
  B2 --> R
  B3 --> R
  R --> E1
  R --> E2
  R --> E3
  A1["most nodes"] -.->|"environment = production"| E1
  A2["a test node"] -.->|"puppet agent -t --environment feature_new_motd"| E3
```

Each branch has **its own Puppetfile**. So a feature branch can test a newer nginx
module version without affecting production. Typical workflow:

1. `git checkout -b feature_x` in the control repo, make changes, push.
2. r10k deploys a `feature_x` environment (usually triggered by a git webhook).
3. Run a test node against it: `puppet agent -t --environment feature_x --noop`, then without `--noop`.
4. Merge to `production` and the change rolls out. Delete the branch and r10k removes the environment.

Environment names must match `[a-z0-9_]+`. That's why branches use underscores.
`r10k.yaml` can auto-correct `feature-x` → `feature_x` (`invalid_branches`).

### Run it locally

```bash
lab/r10k-deploy-demo.sh
```

This creates a local bare git repo standing in for GitHub/GitLab, pushes
`production` plus a `feature_new_motd` branch (with a different stdlib version and
Hiera value), runs a real `r10k deploy environment --modules`, and shows that you
get one environment directory per branch, each with its own modules. Look around
in `lab/.work/environments/` afterwards. Note the `.r10k-deploy.json` that r10k
leaves in each environment.

## The Puppetfile

It's a Ruby DSL, but you only need a few forms. The annotated real one:
[control-repo/Puppetfile](../control-repo/Puppetfile).

```ruby
forge 'https://forgeapi.puppet.com'    # default Forge, optional

# Forge modules: '<author>-<name>', '<exact version>'
mod 'puppetlabs-stdlib', '10.2.0'
mod 'puppetlabs-concat', '10.1.0'
mod 'puppet-nginx',      '8.4.0'       # author "puppet" = Vox Pupuli

# Git modules: pin with :tag, :commit, :branch or :ref
mod 'inifile',
  :git => 'https://github.com/puppetlabs/puppetlabs-inifile.git',
  :tag => 'v6.6.1'

mod 'internal_app',
  :git    => 'git@gitlab.example.com:puppet/internal_app.git',
  :branch => :control_branch,          # use the same branch name as the control repo...
  :default_branch => 'main'            # ...or this if it doesn't exist
```

| Form | Behaviour | Use? |
|---|---|---|
| `mod 'a-b', '1.2.3'` | exact Forge version | ✅ production |
| `mod 'a-b'` | latest version *at first install*, then **never updated** | ❌ surprising |
| `mod 'a-b', :latest` | upgrades on every deploy | ❌ non-reproducible |
| `:git` + `:tag` / `:commit` | pinned git | ✅ |
| `:git` + `:branch => 'main'` | floats with the branch | ⚠️ dev only |
| `:branch => :control_branch` | follows control-repo branch | ✅ for in-house modules developed together with the control repo |
| `mod 'x', :local => true` | r10k leaves `modules/x` alone | rare |

The **module name** (the part after `-`, or the first arg for git modules) becomes the
directory name under `modules/`. `mod 'puppet-nginx'` → `modules/nginx`, the same name
the code uses (`class nginx`). So **two modules with the same short name can't coexist**
(`puppetlabs-docker` vs `garethr-docker`).

### ⚠️ Gotcha 1: r10k does not resolve dependencies

Unlike `apt`, `pip` or `npm`, r10k installs **exactly** what's listed. If you add
`puppet-nginx`, you must also list `puppetlabs-concat` and `puppetlabs-stdlib`
yourself, with versions that satisfy every module's `metadata.json`.

Soft dependencies aren't in `metadata.json` at all. This lab hit one: `puppet-nginx`
wants the `apt` module, but only when `manage_repo => true`. Without it you get:

```text
Error: Could not find class ::apt for web01.example.com
  (file: .../modules/nginx/manifests/package/debian.pp, line: 22)
```

To work out dependencies, read each module's `metadata.json` and README. You can
also let a resolver suggest a list: `puppet module install <mod> --modulepath /tmp/x`
installs the dependency tree, then you copy the versions into the Puppetfile. Some
teams use tools like `ra10ke` (`rake r10k:dependencies`, `r10k:validate`) in CI.

### ⚠️ Gotcha 2: r10k purges `modules/`

Anything in `modules/` that isn't in the Puppetfile gets **deleted** on deploy. That's
why your own modules live in `site-modules/`, and why `modules/` is in `.gitignore`.

## r10k commands

| Command | What it does |
|---|---|
| `r10k puppetfile install` | install the Puppetfile in the *current directory* into `./modules`. No git branches involved. Good for local dev (`lab/r10k.sh`). |
| `r10k puppetfile check` | syntax-check the Puppetfile |
| `r10k puppetfile purge` | remove modules not in the Puppetfile |
| `r10k deploy environment` | fetch the control repo; create/update/remove one environment per branch (code only) |
| `r10k deploy environment --modules` (`-m`) | ...and install each environment's Puppetfile. **The usual command.** |
| `r10k deploy environment production -m` | only that one branch |
| `r10k deploy module nginx -e production` | update one module |
| `r10k deploy display --fetch` | show what r10k knows about sources/branches |
| add `--verbose`, `--incremental` | logging; skip unchanged pinned modules (faster) |

### r10k.yaml (server-side config)

Usually at `/etc/puppetlabs/r10k/r10k.yaml`:

```yaml
---
cachedir: /opt/puppetlabs/puppet/cache/r10k
sources:
  main:                                          # arbitrary name
    remote: git@github.com:myorg/control-repo.git
    basedir: /etc/puppetlabs/code/environments
    # prefix: true   # with several sources: env names become main_production, ...
deploy:
  purge_levels: [deployment, environment, puppetfile]
  generate_types: true   # run `puppet generate types` so custom types are environment-isolated
```

## The free ecosystem around this

- **r10k**: what's shown here. Ruby, the reference implementation.
- **g10k**: a faster drop-in written in Go, reads the same Puppetfile.
- **webhook-go** (Vox Pupuli): small service that runs r10k when GitHub/GitLab sends a push webhook.
- **Code Manager**: the Puppet *Enterprise* equivalent. You can ignore it.
- **librarian-puppet**: an older alternative that *does* resolve dependencies. Rarely used now.
- **onceover / rspec-puppet**: CI testing of a control repo ("does every role compile?").

## Exercises

1. Add `saz-sudo` to the Puppetfile, run `lab/r10k.sh`, and use it in `profile::base`
   to give the `ops` user sudo. (Check its README for the `sudo::conf` defined type.)
2. Change `puppet-nginx` to an older version, run `lab/r10k.sh`, and see what r10k does.
3. Remove `puppetlabs-concat` from the Puppetfile, run `lab/r10k.sh` and then
   `lab/apply.sh web01.example.com webserver`. Read the error.
4. In `lab/r10k-deploy-demo.sh`, add a third branch with a `-` in its name and
   check what the environment directory is called.

---
Next: [7. Conventions & reading real-world code](07-conventions-and-reading-code.md)
