# 7. Conventions & reading real-world code

## Finding your way around an unknown control repo

Follow the same path Puppet takes:

```mermaid
flowchart TD
  A["1. environment.conf<br/>→ modulepath (where's my code vs. 3rd-party?)"] --> B["2. manifests/site.pp<br/>→ how are nodes classified? (roles? node blocks? hiera 'classes'?)"]
  B --> C["3. role::&lt;x&gt;<br/>→ which profiles?"]
  C --> D["4. profile::&lt;y&gt;<br/>→ which component modules / resources, which params?"]
  D --> E["5. hiera.yaml<br/>→ hierarchy levels: which facts drive data?"]
  E --> F["6. data/**<br/>→ actual values: grep for the class name"]
  F --> G["7. Puppetfile<br/>→ module versions → read that version's REFERENCE.md"]
```

Practical tricks:

```bash
# Which data configures profile::webserver?
grep -rn 'profile::webserver::' data/

# Where is class foo::bar::baz defined? (autoloader rule)
ls */foo/manifests/bar/baz.pp

# Who includes profile::x?
grep -rnE "(include|contain|require|class \{)\s*'?(::)?profile::x\b" site-modules/

# What would change on a node? (agent/server setup)
puppet agent -t --noop
```

## Style conventions (the [Puppet style guide](https://www.puppet.com/docs/puppet/8/style_guide.html))

| Convention | Example |
|---|---|
| 2-space indent, no tabs | |
| Align `=>` arrows within a resource | `ensure  => file,`<br/>`content => ...,` |
| Trailing comma after the last attribute | |
| `ensure` first | |
| Single quotes unless interpolating | `'static'` vs `"${var}"` |
| Always quote file modes | `mode => '0644'` |
| Variables in strings with braces | `"${foo}"` not `"$foo"` |
| No `::` prefix on top-scope classes/facts any more | `include nginx`, `$facts['os']` (not `::nginx`, `$::osfamily`) |
| Typed class parameters | `Integer $port = 80` |
| Documentation comments in [puppet-strings](https://www.puppet.com/docs/puppet/8/puppet_strings.html) format | `# @summary`, `# @param port` |
| One class/define per file, path matches name | |
| Module names: lowercase, letters/digits/underscore | `my_app` (no dashes) |

Tooling:

- **`puppet parser validate <files>`**: syntax check. `lab/puppet.sh puppet parser validate /lab/control-repo/site-modules`
- **puppet-lint**: style checks (`gem install puppet-lint`).
- **PDK** (Puppet Development Kit) / **voxbox** (Vox Pupuli's container with lint, rspec, etc.): scaffold modules and run tests.
- **rspec-puppet**, **onceover**: unit tests and "does every role compile" tests.

## Legacy patterns you'll meet

A lot of production code predates Puppet 4/5. Here are the old forms and what they mean today:

| You see | It means / modern equivalent |
|---|---|
| `$::osfamily`, `$::fqdn`, `$operatingsystem` | legacy top-scope facts → `$facts['os']['family']`, `$facts['networking']['fqdn']`. (Legacy facts are off by default in Puppet 8!) |
| `class foo inherits foo::params` + `params.pp` | OS-specific defaults → module Hiera data (`data/` + `hiera.yaml` in the module) |
| `hiera('key')`, `hiera_array()`, `hiera_hash()` | → `lookup('key')` with merge strategy |
| `hiera_include('classes')` | → `lookup('classes', Array, 'unique', []).include` |
| `create_resources('user', $users)` | → `$users.each \|$k, $v\| { user { $k: * => $v } }` |
| `validate_string($x)`, `validate_re()` | → data types on params: `String $x`, `Pattern[/re/]` |
| `template('mod/x.erb')` with `@var` | still valid ERB; new code prefers EPP |
| `import 'nodes/*.pp'` in site.pp | removed; the `manifests/` *directory* is loaded instead |
| `node default inherits basenode` | node inheritance, removed in Puppet 4 |
| Unquoted `ensure => present` etc. | fine. Bare words are strings. |
| `Class['a'] -> Class['b']` around non-`contain`ed classes | ordering may not do what the author thought (see `contain`) |

## Common errors and what they actually mean

| Error | Usual cause |
|---|---|
| `Duplicate declaration: File[/x] is already declared` | two places manage the same resource. Find both (`grep -rn "'/x'"`), move it to one profile, or use `stdlib::ensure_packages` for packages. |
| `Could not find class ::foo` | module missing from Puppetfile / modulepath, or a typo, or the file is in the wrong path for the autoloader |
| `Class[Foo]: expects a value for parameter 'bar'` | no Hiera key `foo::bar` matched for this node. Use `puppet lookup --explain foo::bar`. |
| `parameter 'x' expects a String value, got Integer` | Hiera YAML type mismatch (YAML `80` is an integer, `'80'` a string) |
| `Found 1 dependency cycle` | `->`/`require` loops. Use `--graph` to get a `.dot` file. |
| `Unknown function: 'stdlib::...'` | stdlib missing, or too old for that function name |
| `Evaluation Error: Unknown variable: '::osfamily'` | legacy fact in Puppet 8; use `$facts[...]` |

## Cheat sheet

```puppet
# resource                         # reference          # ordering
file { '/x': ensure => file }      File['/x']           A -> B   A ~> B

# class definition / declaration
class p::x (String $a = 'd') { }   include p::x         class { 'p::x': a => 'v' }

# defined type
define p::y (Integer $n) { }       p::y { 'one': n => 1 }

# data
$v = lookup('key', String, 'first', 'default')
$facts['os']['family']   $trusted['certname']

# iteration
$list.each |$i| { }   $hash.each |$k, $v| { }   $list.map |$i| { }   $list.filter |$i| { }

# templates
epp('mod/f.epp', { 'p' => $v })    template('mod/f.erb')   'puppet:///modules/mod/f'
```

```bash
puppet apply [--noop] [--debug] file.pp             # run code locally
puppet parser validate file.pp                      # syntax
puppet resource <type> [<title>]                    # inspect actual state as code
puppet describe <type>                              # type docs
puppet lookup --explain <key> [--node <name>]       # hiera debugging
facter [-p] [fact.path]                             # facts
puppet config print modulepath --environment x      # effective settings
r10k puppetfile install --verbose                   # install Puppetfile → ./modules
r10k deploy environment --modules --verbose         # all branches → environments
```

---
Next: [8. Versions in the wild: Puppet 7, 8, 9 and OpenVox](08-versions-in-the-wild.md)
