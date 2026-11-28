# 2. The Puppet language

Each section below has a runnable file in [examples/](../examples/). Read the doc,
then run the file and change things.

```bash
lab/puppet.sh puppet apply /lab/examples/01-resources.pp
lab/puppet.sh bash          # interactive shell; repo mounted at /lab, puppet on PATH
```

## Resources ([example 01](../examples/01-resources.pp))

```puppet
file { '/etc/motd':          # type { 'title':
  ensure  => file,           #   attribute => value,
  content => "Hello\n",
  mode    => '0644',         # quote modes!
}                            # }
```

- **type** is lowercase. **title** must be unique per type across the *whole catalog*.
  Declaring `File['/etc/motd']` twice anywhere (even in two different modules) gives a
  "Duplicate declaration" error. This is one of the most common errors in real code.
- The **namevar** (e.g. `path` for `file`, `name` for `package`) identifies the thing
  on the system and defaults to the title.
- **`ensure`** is the key attribute. Common values:

| Type | `ensure` values |
|---|---|
| `package` | `installed`/`present`, `latest`, `absent`, `purged`, `'1.2.3-1'` |
| `file` | `file`, `directory`, `link`, `absent` |
| `service` | `running`, `stopped` (plus separate `enable => true/false`) |
| `user`/`group` | `present`, `absent` |

### Core types you'll see constantly

| Type | Typical use |
|---|---|
| `package` | install software |
| `file` | files, directories, symlinks; content from `content =>` or `source =>` |
| `service` | start/stop/enable daemons |
| `user`, `group` | accounts |
| `exec` | run a command. **Always** guard it with `creates`, `onlyif`, `unless` or `refreshonly`, otherwise it runs on every single run. |
| `cron` | crontab entries (since Puppet 6 it lives in a bundled "core module", `cron_core`, but you use it the same way) |
| `notify` | print a message (debugging) |

## Resource references, ordering, refresh ([example 02](../examples/02-ordering-and-notifications.pp))

A **reference** uses a capitalised type: `File['/etc/motd']`, `Package['nginx']`,
`Class['nginx']`, `Profile::Devtools::User['alice']`.

```mermaid
flowchart LR
  P["Package['nginx']"] -->|"require / before / ->"| F["File['/etc/nginx/nginx.conf']"]
  F -->|"subscribe / notify / ~>"| S["Service['nginx']"]
  style S fill:#fde68a,color:#000
```

| Metaparameter | Arrow | Meaning |
|---|---|---|
| `before => X` | `self -> X` | apply me first |
| `require => X` | `X -> self` | apply X first |
| `notify => X` | `self ~> X` | me first, and *refresh* X if I changed |
| `subscribe => X` | `X ~> self` | X first, and refresh me if X changed |

"Refresh" means: a `service` restarts, an `exec` with `refreshonly => true` runs.
This **package → config → service** pattern is everywhere.

Puppet also **autorequires** obvious relationships: a file requires its parent
directory, a user requires its group, and so on, as long as both are managed.

## Variables & data types ([example 03](../examples/03-variables-types-conditionals.pp))

```puppet
$port  = 8080                       # Integer
$name  = 'web'                      # single quotes: literal
$msg   = "Serving ${name} on ${port}" # double quotes: interpolation
$list  = ['a', 'b']
$hash  = { 'key' => 'value', 'n' => 1 }
$list[0]      $hash['key']    $facts['os']['family']
```

- **Variables are immutable** within a scope. You can't reassign, so you compute new
  values with functions and `map`/`filter` instead.
- **Scope:** a variable in class `foo` is readable elsewhere as `$foo::varname`. Avoid
  depending on that; pass parameters instead.
- **Data types** go in front of parameters and validate input at compile time:
  `String`, `String[1]`, `Integer[1,65535]`, `Boolean`, `Array[String]`,
  `Hash[String, Integer]`, `Optional[String]`, `Enum['a','b']`, `Variant[String, Integer]`,
  `Struct[{ port => Integer, name => String }]`, and from stdlib `Stdlib::Port`,
  `Stdlib::Absolutepath`, `Stdlib::Fqdn`...
- `undef` is Puppet's null.

## Conditionals

```puppet
if $facts['os']['family'] == 'Debian' { ... } elsif ... { ... } else { ... }
unless $x { ... }

case $facts['os']['name'] {
  'Ubuntu', 'Debian': { ... }
  /^Rocky|Alma/:      { ... }       # regex
  default:            { ... }
}

$pkg = $facts['os']['family'] ? {   # "selector": an expression that returns a value
  'RedHat' => 'httpd',
  default  => 'apache2',
}
```

Operators: `==` (case-*insensitive* for strings!), `!=`, `=~` (regex or type match),
`in`, `and`, `or`, `!`.

## Iteration & functions ([example 04](../examples/04-iteration-and-functions.pp))

```puppet
$users.each |String $u| { user { $u: ensure => present } }
$hash.each  |$key, $value| { ... }

$upper = $users.map    |$u| { upcase($u) }
$big   = $sizes.filter |$s| { $s > 100 }
```

The `each` + hash-from-Hiera pattern is how most data-driven config is written today
(see [profile::base](../control-repo/site-modules/profile/manifests/base.pp)).

You can call a function as `join($a, ',')` or as `$a.join(',')`. Namespaced
functions such as `stdlib::ensure_packages` come from modules. The
[function reference](https://www.puppet.com/docs/puppet/8/function.html) lists the
built-ins.

Useful ones: `lookup()`, `include`, `epp()`, `template()`, `file()`, `pick()` (stdlib),
`dig()`, `merge()`, `notice()`/`warning()`/`fail()`, `sprintf()`, `split()`/`join()`.

### The splat `*` (attribute splat)

```puppet
user { $name:
  ensure => present,
  *      => $attrs,     # merge a hash of extra attributes in
}
```

This often appears in data-driven profiles. It replaced the old `create_resources()`.

## Templates

Two template languages:

| | **EPP** (`.epp`) | **ERB** (`.erb`) |
|---|---|---|
| Language | Puppet | Ruby |
| Function | `epp('mod/file.epp', { 'x' => 1 })` | `template('mod/file.erb')` |
| Variables | **explicit** parameters declared at the top | implicitly sees all variables in the calling scope (`@var`) |
| Status | preferred for new code | still very common in older modules |

```epp
<%- | String $message, Integer $port = 80 | -%>
# Managed by Puppet
message = <%= $message %>
<% if $port != 80 { -%>
port = <%= $port %>
<% } -%>
```

`<%= %>` outputs, `<% %>` runs code, the `-` trims whitespace/newlines.
See [motd.epp](../control-repo/site-modules/profile/templates/motd.epp).

## Static files: `source` vs `content`

```puppet
file { '/etc/foo.conf':
  source  => 'puppet:///modules/profile/foo.conf',   # copies profile/files/foo.conf
}
file { '/etc/bar.conf':
  content => epp('profile/bar.conf.epp', {...}),     # rendered from profile/templates/
}
```

Note the URL: `puppet:///modules/<module>/<path>` maps to `<module>/files/<path>`.
The word `files/` is **not** in the URL.

## Exercises

1. In example 01, change `hello.txt`'s mode, then re-run with `--noop` (dry run).
2. In example 02, add a `notify => Exec['reload demo app']` from `File['/tmp/step3']`.
   Run it twice in `lab/puppet.sh bash` and see when the exec fires.
3. Declare the same `file` title twice in a scratch `.pp` file and read the error.
4. Run `puppet resource user root` and turn the output into your own `user` resource.

---
Next: [3. Classes, defined types & modules](03-classes-and-modules.md)
