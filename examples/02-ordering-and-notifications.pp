# 02 — Ordering & refresh.
# Run:  lab/puppet.sh puppet apply /lab/examples/02-ordering-and-notifications.pp
#
# Puppet builds a dependency GRAPH (the catalog). Resources without
# relationships may be applied in any order (in practice: manifest order).
# Make dependencies explicit with metaparameters or chaining arrows:
#
#   require   => Type['title']   "apply that one before me"
#   before    => Type['title']   "apply me before that one"
#   subscribe => Type['title']   require + "refresh me if that one changed"
#   notify    => Type['title']   before  + "refresh that one if I changed"
#
#   A -> B     same as before/require
#   A ~> B     same as notify/subscribe
#
# Resource REFERENCES use a Capitalised type: File['/etc/x'], Package['nginx'],
# Class['profile::base'].

# A fresh container has no apt package lists, so refresh them first —
# but only if they're missing (the `unless` guard keeps this idempotent).
exec { 'apt-get update':
  command  => '/usr/bin/apt-get update -qq',
  unless   => '/usr/bin/test -n "$(ls /var/lib/apt/lists/ | grep _Packages)"',
  provider => shell,
  before   => Package['cron'],
}

# The classic trio: Package -> Config file ~> Service
# (here we use an exec in place of a service, so it runs in a plain container)
package { 'cron':
  ensure => installed,
}

file { '/etc/demo-app.conf':
  ensure  => file,
  content => "port = 8080\n",
  require => Package['cron'],          # metaparameter style
}

exec { 'reload demo app':
  command     => '/bin/echo "app reloaded at $(date)" >> /tmp/demo-app.log',
  provider    => shell,
  refreshonly => true,                 # ONLY run when notified by a change
  subscribe   => File['/etc/demo-app.conf'],
}

# Chaining-arrow style, often used in classes:
file { '/tmp/step1': ensure => file, content => "1\n" }
file { '/tmp/step2': ensure => file, content => "2\n" }
file { '/tmp/step3': ensure => file, content => "3\n" }

File['/tmp/step1'] -> File['/tmp/step2'] -> File['/tmp/step3']

# Exercise: in a throwaway container nothing persists between runs, so open a
# shell to run it twice:   lab/puppet.sh bash
#                          puppet apply examples/02-ordering-and-notifications.pp   (x2)
# The exec shouldn't run the 2nd time. The exec shouldn't run the 2nd time.
# Then change the content of /etc/demo-app.conf above and run again:
# the file changes -> the exec gets a refresh event and runs.
