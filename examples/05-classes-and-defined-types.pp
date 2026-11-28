# 05 — Classes vs defined types, and how classes get declared.
# Run:  lab/puppet.sh puppet apply /lab/examples/05-classes-and-defined-types.pp
#
# Normally each class/define lives in its own file inside a module (see
# docs/03). Putting them in one file here is ONLY for the demo.

# ---- A class: a named bundle of resources, applied AT MOST ONCE per node ----
class motd (
  String  $message = 'Default message',   # parameter with a default
  Boolean $show_os = true,
) {
  $os_line = $show_os ? {
    true    => "OS: ${facts['os']['name']}\n",
    default => '',
  }
  file { '/tmp/motd-demo':
    ensure  => file,
    content => "${message}\n${os_line}",
  }
}

# ---- A defined type: a reusable resource you can declare MANY times ----
define vhost (
  Integer $port,
  String  $docroot = "/srv/${title}",   # $title = the instance name
) {
  file { "/tmp/vhost-${title}.conf":
    ensure  => file,
    content => "server ${title} listen ${port} root ${docroot}\n",
  }
}

# ---- Declaring a class: two styles ----
# 1) include-like (idempotent; may be repeated; params come from Hiera/defaults)
include motd
include motd          # fine — still only applied once

# 2) resource-like (pass params directly; may appear only ONCE, and not
#    together with an earlier include that already evaluated the class)
# class { 'motd':
#   message => 'Set directly',
# }
# -> With the includes above this would be a "Duplicate declaration" error.
#    That's why best practice is: include + Hiera data for parameters.

# ---- Declaring defined-type instances ----
vhost { 'www':      port => 80 }
vhost { 'intranet': port => 8080, docroot => '/data/intra' }
# vhost { 'www': port => 81 }   # <- Error: duplicate title for Vhost['www']

# Referencing them works like built-in types:
notify { 'after vhosts':
  require => Vhost['www'],
}
