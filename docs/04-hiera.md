# 4. Hiera: separating data from code

In most real control repos, **you change what gets installed by editing YAML in
`data/`, not `.pp` files**. That makes Hiera the part you'll touch most.

## The idea

Code says *how* to manage something. Data says *with which values*, and the values
differ by node, role, OS, datacenter, and so on.

```puppet
class profile::base (
  Array[String] $packages,          # <- no value in code...
) { stdlib::ensure_packages($packages) }
```

```yaml
# data/common.yaml
profile::base::packages: [curl, tree]       # <- ...it comes from Hiera
```

## Automatic parameter lookup (APL)

When a class is declared, Puppet resolves **each parameter** in this order:

```mermaid
flowchart TD
  A["class profile::base declared<br/>parameter $packages"] --> B{"Passed explicitly?<br/>class { 'profile::base': packages => ... }"}
  B -- yes --> V1[use it]
  B -- no --> C{"Hiera has key<br/><b>profile::base::packages</b> ?"}
  C -- yes --> V2[use Hiera value]
  C -- no --> D{"Default in the<br/>class signature?"}
  D -- yes --> V3[use default]
  D -- no --> E["compile error:<br/>expects a value for parameter 'packages'"]
```

The key is always **`<full class name>::<parameter name>`**. That's why Hiera files
are full of keys like `nginx::worker_processes: 4` and `profile::webserver::sites: {...}`.
It's also why you can tune any Forge module's class params from YAML without touching code.

> APL only works for **classes**, not defined types. For those, a profile looks up a
> hash and iterates over it (the `sites` pattern in [profile::webserver](../control-repo/site-modules/profile/manifests/webserver.pp)).

Explicit lookups exist too. Prefer APL in profiles, but you'll see this:

```puppet
$ntp_servers = lookup('ntp_servers', Array[String], 'unique', [])
#                     key            type          merge     default
```

## The hierarchy

[control-repo/hiera.yaml](../control-repo/hiera.yaml):

```yaml
version: 5
defaults:
  datadir: data
  data_hash: yaml_data
hierarchy:
  - name: "Per-node overrides"
    path: "nodes/%{trusted.certname}.yaml"
  - name: "Per-role data"
    path: "role/%{facts.role}.yaml"
  - name: "Virtualisation platform"
    path: "virtual/%{facts.virtual}.yaml"
  - name: "OS family"
    path: "os/%{facts.os.family}.yaml"
  - name: "Defaults for everyone"
    path: "common.yaml"
```

`%{...}` is interpolated **per node** from facts and trusted data. For node `web01`
with role `webserver` on Ubuntu, the hierarchy resolves to:

```mermaid
flowchart TB
  N["data/nodes/web01.example.com.yaml"] --> R["data/role/webserver.yaml"]
  R --> V["data/virtual/hyperv.yaml (missing → skipped)"]
  V --> O["data/os/Debian.yaml"]
  O --> C["data/common.yaml"]
  style N fill:#bbf7d0,color:#000
  style C fill:#e5e7eb,color:#000
  style V stroke-dasharray: 5 5
```

Searched **top to bottom**. With the default merge behaviour, the **first file that
has the key wins** and the rest are ignored for that key.

## Merge behaviours

What if a key exists at several levels?

| Strategy | Effect | Typical use |
|---|---|---|
| `first` (default) | most specific value wins, whole value replaced | scalars, things you want to fully override |
| `unique` | arrays from all levels concatenated, duplicates removed | package lists, admin user lists |
| `hash` | top-level keys of hashes merged (specific wins per key) | |
| `deep` | hashes merged recursively | nested config hashes |

Set it per key, *in the data*, with `lookup_options`, as in
[data/common.yaml](../control-repo/data/common.yaml):

```yaml
lookup_options:
  profile::base::app_settings:
    merge: deep
```

### See it for yourself (the lab hit exactly this)

`data/nodes/web01.example.com.yaml` only sets `app_settings.main.log_level: debug`.

- With `merge: deep`, web01's `/etc/lab/app.ini` has all four settings, with `log_level = debug`.
- **Comment out** the `lookup_options` block and re-run `lab/apply.sh web01.example.com webserver`.
  Now the node-level hash *replaces* the common one, and three settings go away from Puppet's
  view. (The `ini_setting` lines already in the file stay, because Puppet only manages what's
  in the catalog. Use `lab/reset.sh` for a clean node.)

Also note `profile::base::packages`. `data/os/Debian.yaml` repeats `curl` and `tree`
because the lookup is `first`. Try `merge: unique` on it and remove the duplicates.

## Debugging lookups: `puppet lookup --explain`

This is the most useful Hiera command. It shows every level searched and what was found:

```bash
lab/apply.sh web01.example.com webserver        # make sure the node exists
lab/shell.sh web01.example.com \
  puppet lookup --environment production --certname web01.example.com \
  --explain profile::base::motd_message
```

Facts used in the hierarchy (like `role`) must be present when you run `lookup`. In
this lab, add `-e FACTER_role=webserver` or pass `--facts`. Simplest:

```bash
docker exec -e FACTER_role=webserver puppet-node-web01-example-com \
  /opt/puppetlabs/bin/puppet lookup --environment production \
  --certname web01.example.com --explain profile::base::app_settings
```

When I first built this lab, `--explain` showed `virtual/hyperv.yaml`. Facter in a
WSL2 container reports the Hyper-V host, not `docker`. That's why the lab has no
`virtual/docker.yaml`. **Check your facts before you build a hierarchy on them.**

## The three Hiera layers

```mermaid
flowchart LR
  G["1. Global<br/>/etc/puppetlabs/puppet/hiera.yaml<br/>(rarely used, eyaml secrets sometimes)"] --> E["2. Environment<br/>&lt;control-repo&gt;/hiera.yaml + data/<br/><b>← where you work</b>"] --> M["3. Module<br/>&lt;module&gt;/hiera.yaml + data/<br/>(the module's own defaults)"]
```

All three are searched in that order and combined. Module data can only set keys
in its own namespace (`nginx::*` in the nginx module). That's how modern modules
ship OS-specific defaults instead of the old `params.pp`.

## Conventions & good practice

- **Keep the hierarchy short.** Typical levels: node → role → (datacenter/zone) → OS → common.
- Use **`trusted.certname`** for the node level, not `facts.fqdn`. Trusted data comes from
  the node's certificate and can't be spoofed by the node.
- **Data in Hiera, logic in profiles.** No business logic in YAML.
- **Don't** look up Hiera keys from *component modules* with `lookup()`. Pass values
  in through class parameters.
- Avoid deep per-node overrides. If many nodes share an override, it's a role or another level.
- **Secrets:** use [hiera-eyaml](https://github.com/voxpupuli/hiera-eyaml) (encrypted values
  inside YAML, `ENC[PKCS7,...]`). You'll recognise it by `lookup_key: eyaml_lookup_key` in `hiera.yaml`.
- Quote strings that YAML might misread: `'0644'`, `'yes'`, `'on'`, `'1.10'`.

## Exercises

1. Add `data/nodes/dev01.example.com.yaml` that gives `alice` the editor `nano`. That
   requires a new Hiera-driven parameter on `profile::devtools`. Think about whether
   it should be a hash (`developers: { alice: { editor: nano } }`).
2. Change `profile::base::packages` to use `merge: unique` and de-duplicate the YAML.
3. Run `--explain` on a key that doesn't exist and read the output.

---
Next: [5. Roles & profiles](05-roles-and-profiles.md)
