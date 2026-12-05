# 5. Roles & profiles

The **roles & profiles** pattern is the de-facto standard for structuring Puppet
code. It's a convention and not a language feature, but almost every control repo
you'll meet uses it, sometimes imperfectly.

## The three layers

```mermaid
flowchart TB
  subgraph node["Node: web01.example.com"]
    direction TB
    R["<b>role::webserver</b><br/>'what is this machine?'<br/>business name, exactly one per node"]
  end
  R --> PB["<b>profile::base</b><br/>'which technology stack, configured our way'"]
  R --> PW["<b>profile::webserver</b>"]
  PB --> S["stdlib"]
  PB --> I["inifile"]
  PB --> X["(built-in types:<br/>file, user, package)"]
  PW --> N["<b>nginx</b><br/>component module<br/>generic, from the Forge"]
  H[("Hiera data")] -.->|class params| PB
  H -.->|class params| PW
  H -.->|"nginx::* keys (optional)"| N
```

| Layer | Answers | Contains | Rules |
|---|---|---|---|
| **Role** | "What is this machine for?" (`role::webserver`, `role::ci_runner`) | only `include profile::...` | no params, no resources, no lookups. A node gets **exactly one** role. |
| **Profile** | "How do we set up technology X here?" (`profile::webserver`, `profile::base`) | declares component modules + resources + logic | params come from Hiera. A profile can include other profiles. |
| **Component module** | "How do I manage nginx in general?" | generic, reusable code | knows nothing about your site. Usually from the Forge. |

## In this repo

| File | Layer |
|---|---|
| [manifests/site.pp](../control-repo/manifests/site.pp) | classifies the node: picks the role |
| [role/manifests/webserver.pp](../control-repo/site-modules/role/manifests/webserver.pp) | role |
| [profile/manifests/base.pp](../control-repo/site-modules/profile/manifests/base.pp) | profile (packages, motd, users, ini settings) |
| [profile/manifests/webserver.pp](../control-repo/site-modules/profile/manifests/webserver.pp) | profile that wraps the Forge `nginx` module |
| `modules/nginx`, `modules/stdlib`... | component modules (from [Puppetfile](../control-repo/Puppetfile)) |
| [data/](../control-repo/data/) | Hiera data feeding the profiles |

## "I want to install X on Y": where does the change go?

This is the practical question, so here is a decision guide:

```mermaid
flowchart TD
  Q["I want to install/configure something"] --> A{"Does an existing profile<br/>already manage this kind of thing<br/>(e.g. a package list)?"}
  A -- yes --> D["<b>Edit Hiera data</b><br/>at the right level<br/>(common / os / role / node)"]
  A -- no --> B{"Is there a Forge module<br/>for the technology?"}
  B -- yes --> C["1. add it (and its deps) to the <b>Puppetfile</b><br/>2. write/extend a <b>profile</b> that uses it<br/>3. put values in <b>Hiera</b>"]
  B -- no --> E["write resources in a <b>profile</b><br/>(or a small in-house module if it grows)<br/>values in <b>Hiera</b>"]
  C --> F{"Should every machine<br/>of a kind get it?"}
  E --> F
  F -- "yes" --> G["include the profile from the <b>role</b>(s)"]
  F -- "no, only some of them" --> I["they're a different kind of machine:<br/><b>new role</b> for that subset<br/>(e.g. role::dns next to role::infra)"]
  D --> H["done: run & verify"]
  G --> H
  I --> H
```

On the "no" branch you'll also see a second approach in real code: the profile is
included in the role anyway, and a Hiera value switches it on or off per node
(e.g. `profile::monitoring::enabled: false`). That's fine for small variations, but if
nodes of one role differ in *what they are*, a separate role is clearer.

Examples in this lab:

- *"Install `htop` on all web servers"* → `data/role/webserver.yaml`. But careful: with
  the default `first` merge that would *replace* the package list. Read [doc 4](04-hiera.md#merge-behaviours).
- *"Add a third website"* → add an entry under `profile::webserver::sites` in `data/role/webserver.yaml`.
- *"Our dev boxes need Docker"* → find a Forge module, add it to the Puppetfile, create
  `profile::docker`, include it in `role::devbox`.

## Common deviations you'll see in real code

- **Hiera-based classification** instead of roles: `lookup('classes', ...).include` with
  a `classes:` array in YAML. It works, but it scatters a node's definition across many files.
- **Roles with logic or parameters.** This is a smell. Move the logic into profiles.
- **Profiles named after teams or hosts** (`profile::team_a`, `profile::web01`). Also a smell.
- **Fat `node` blocks in site.pp** with resources in them. That's older style.
- **Role from trusted facts**: `$trusted['extensions']['pp_role']`, set in the node's
  certificate request (`csr_attributes.yaml`). This is the "secure" variant of what our
  lab does with a plain fact.

## Exercises

1. Create `role::database` with `profile::base` plus a new `profile::database`. Start
   with just a `package { 'postgresql': }` and put the package name in Hiera. Apply it:
   `lab/apply.sh db01.example.com database`.
2. Better: find the `puppetlabs-postgresql` module on the Forge, add it and its
   dependencies to the Puppetfile, run `lab/r10k.sh`, and use it in your profile.
   (Look at its `metadata.json` to see which dependencies you need.)
3. Install `htop` only on web servers without losing the base packages. There are
   several valid answers.

---
Next: [6. Control repo, Puppetfile & r10k](06-control-repo-r10k.md)
