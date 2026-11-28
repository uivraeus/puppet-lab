# 3. Classes, defined types & modules

Runnable: [examples/05-classes-and-defined-types.pp](../examples/05-classes-and-defined-types.pp)

## Classes

```puppet
class ntp (
  Array[String] $servers = ['0.pool.ntp.org'],   # typed parameter with default
  Boolean       $manage_service = true,
) {
  package { 'ntp': ensure => installed }
  # ...
}
```

A class is **defined** (the code above) and separately **declared** (used). It is
applied **at most once per node**.

### Declaring a class: `include` vs resource-like

| | `include ntp` | `class { 'ntp': servers => [...] }` |
|---|---|---|
| Can repeat? | Yes, idempotent | No. Only once, and not after an `include` of the same class. |
| Where do params come from? | Hiera (`ntp::servers`), then the default | Given explicitly. Any param not given still comes from Hiera/default. |
| Recommended? | **Yes**, the default choice | OK *inside a profile* to wrap a component module ([profile::webserver](../control-repo/site-modules/profile/manifests/webserver.pp) does this) |

Related: `require ntp` (include + make the current class depend on it) and
`contain ntp` (include + make it "inside" the current class for ordering. Use this
inside a module when other code does `-> Class['mymod']` and expects the inner classes to be ordered too).

## Defined types

```puppet
define myapp::vhost (
  Integer $port,
  String  $docroot = "/srv/${title}",
) {
  file { "/etc/myapp/${title}.conf": ... }   # titles must include $title to stay unique!
}

myapp::vhost { 'www':      port => 80 }
myapp::vhost { 'intranet': port => 8080 }
```

Use a defined type when you need **several instances** of the same bundle.
[profile::devtools::user](../control-repo/site-modules/profile/manifests/devtools/user.pp) is one.
`nginx::resource::server` from the Forge is another.

| | Class | Defined type |
|---|---|---|
| Instances per node | 1 | many (unique `$title` each) |
| Declared with | `include x` / `class { 'x': }` | `x { 'title': }` |
| Gets params from Hiera automatically | **yes** | no |
| Reference | `Class['x']` | `X['title']` |

## Modules: the directory layout

A module is a directory whose name is the module name. Its contents are
**autoloaded** by file path. Puppet finds code by name and never by `import`.

```text
nginx/                          ← module name = directory name
├── manifests/                  ← Puppet code (.pp)
│   ├── init.pp                 ← class nginx            (the "main" class)
│   ├── config.pp               ← class nginx::config
│   ├── service.pp              ← class nginx::service
│   └── resource/
│       └── server.pp           ← define nginx::resource::server
├── templates/                  ← epp('nginx/foo.epp') / template('nginx/foo.erb')
├── files/                      ← source => 'puppet:///modules/nginx/foo'
├── lib/                        ← Ruby plugins, synced to agents
│   ├── facter/                 ←   custom facts
│   └── puppet/
│       ├── type/  provider/    ←   custom resource types & providers
│       └── functions/          ←   Ruby functions
├── functions/                  ← functions written in Puppet language (.pp)
├── types/                      ← custom data type aliases (Nginx::Something)
├── facts.d/                    ← external facts (yaml/json/scripts)
├── data/  + hiera.yaml         ← module-level Hiera defaults
├── spec/                       ← tests (rspec-puppet)
├── metadata.json               ← name, version, dependencies, supported OS
├── REFERENCE.md                ← generated docs of all classes/params (puppet-strings)
└── README.md
```

### The autoloader naming rule (memorise this)

```mermaid
flowchart LR
  A["class <b>profile::devtools::user</b>"] --> B["module: <b>profile</b>"]
  A --> C["path: <b>manifests/devtools/user.pp</b>"]
  D["class <b>nginx</b>"] --> E["nginx/manifests/<b>init.pp</b>"]
  F["epp('<b>profile/motd.epp</b>')"] --> G["profile/<b>templates</b>/motd.epp"]
  H["'puppet:///modules/<b>profile/x.conf</b>'"] --> I["profile/<b>files</b>/x.conf"]
```

- First segment of the name = module directory. The remaining segments = path under `manifests/`.
- A module's main class (same name as the module) lives in `init.pp`.
- One class or define per file, and the file name must match.

When you read an unknown codebase and see `include foo::bar::baz`, go straight to
`<modulepath>/foo/manifests/bar/baz.pp`.

### Where does Puppet look for modules? `modulepath`

Set per environment in [environment.conf](../control-repo/environment.conf):

```ini
modulepath = site-modules:modules:$basemodulepath
```

Puppet tries the directories in order. In a typical control repo:

- `site-modules/` (some repos say `site/`): **your own** modules, committed to the
  control repo. Usually `role`, `profile`, and maybe a few small in-house modules.
- `modules/`: **third-party** modules, installed by r10k from the `Puppetfile`.
  Git-ignored, never edited by hand.

## Component modules vs your own

```mermaid
flowchart TB
  subgraph yours["site-modules/ (your code, in the control repo)"]
    R[role::webserver] --> P1[profile::base]
    R --> P2[profile::webserver]
  end
  subgraph forge["modules/ (from Puppetfile via r10k)"]
    N[nginx]
    S[stdlib]
    I[inifile]
    C[concat]
  end
  P2 --> N
  P1 --> S
  P1 --> I
  N --> C
  N --> S
```

**Component modules** (Forge or in-house) manage *one technology* generically:
nginx, postgresql, ssh. They know nothing about your company.
Your **profiles** decide how to use them. See [doc 5](05-roles-and-profiles.md).

## metadata.json

Every Forge module has one. The key parts (from `puppet-nginx` 8.4.0, see
`control-repo/modules/nginx/metadata.json` after running `lab/r10k.sh`):

```json
{
  "name": "puppet-nginx",
  "version": "8.4.0",
  "dependencies": [
    { "name": "puppetlabs/concat", "version_requirement": ">= 4.1.0 < 11.0.0" },
    { "name": "puppetlabs/stdlib", "version_requirement": ">= 5.0.0 < 11.0.0" }
  ],
  "operatingsystem_support": [ ... ],
  "requirements": [ { "name": "openvox", "version_requirement": ">= 8.19.0 < 9.0.0" } ]
}
```

- `dependencies` matter when you write a Puppetfile. **r10k does not resolve them
  for you**, so you list each one yourself ([doc 6](06-control-repo-r10k.md)).
- `requirements` says which Puppet/OpenVox versions the module supports. Older modules
  say `"name": "puppet"`; Vox Pupuli modules now say `openvox`. It's a support promise,
  and nothing enforces it ([doc 8](08-versions-in-the-wild.md#module-compatibility-the-slow-drift)).

## Reading a Forge module efficiently

1. **README.md**: usage examples.
2. **REFERENCE.md**: every class/define/parameter with types and defaults. This is the real API.
3. `manifests/init.pp`: the main class parameters. Most of them can be set from Hiera as `<module>::<param>`.
4. `data/common.yaml` (or legacy `params.pp`): OS-specific defaults.

Try with the installed modules after running `lab/r10k.sh`:

```bash
less control-repo/modules/nginx/REFERENCE.md
grep -n '^\s*[A-Z].*\$' control-repo/modules/nginx/manifests/init.pp | head -40   # parameter list
```

## Exercises

1. In example 05, swap the two `include motd` lines for a resource-like declaration
   with a custom `message`. Then put back one `include` *before* it and read the error.
2. Where is the code for `nginx::resource::location`? Find it without searching.
3. Write a new defined type `profile::devtools::alias` in the right file, declare it
   from `profile::devtools`, and run `lab/apply.sh dev01.example.com devbox`.

---
Next: [4. Hiera: separating data from code](04-hiera.md)
