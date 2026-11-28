# 01 — Resources: the atoms of Puppet.
# Run:  lab/puppet.sh puppet apply /lab/examples/01-resources.pp
#
# Syntax:
#   <type> { '<title>':
#     <attribute> => <value>,
#     ...
#   }
#
# - type      : lowercase (file, package, service, user, group, exec, cron, ...)
# - title     : must be unique per type in the whole catalog
# - namevar   : the attribute that identifies the thing on the system
#               (path for file, name for package/user). Defaults to the title.
# - ensure    : the most important attribute — the desired STATE
#               (present/absent, file/directory/link, running/stopped, installed/latest/'1.2.3')
# Trailing commas are allowed and conventional.

# A directory, then a file inside it
file { '/opt/demo':
  ensure => directory,
  owner  => 'root',
  group  => 'root',
  mode   => '0755',   # always quote modes, otherwise 0755 is parsed as an octal NUMBER
}

file { '/opt/demo/hello.txt':
  ensure  => file,
  content => "Hello from Puppet\n",
  mode    => '0644',
}
# Note: no 'require' needed here — Puppet AUTO-REQUIRES the parent directory
# when both are managed (autorequire). Many types do this (file->dir, file->user owner, ...).

# Title vs namevar: the title is just a label, 'path' is what matters on disk.
file { 'demo symlink':
  ensure => link,
  path   => '/opt/demo/latest',
  target => '/opt/demo/hello.txt',
}

# Packages: ensure => installed | latest | absent | purged | '<version>'
package { 'cowsay':
  ensure => absent,
}

# A group and a user
group { 'demo':
  ensure => present,
}

user { 'demo':
  ensure     => present,
  gid        => 'demo',        # autorequires Group['demo']
  home       => '/home/demo',
  managehome => true,
  shell      => '/bin/bash',
}

# exec runs a command. It's NOT declarative, so guard it to stay idempotent:
# creates / onlyif / unless / refreshonly.
exec { 'generate demo id':
  command => '/usr/bin/date +%s > /opt/demo/id',
  creates => '/opt/demo/id',    # skip if this file already exists
}

# notify just prints a message (useful for debugging; always reports a "change")
notify { 'done':
  message => 'Example 01 finished',
}

# Try afterwards (inside a container):
#   puppet resource file /opt/demo/hello.txt   -> shows current state as Puppet code
#   puppet resource user                        -> lists ALL users as Puppet code
#   puppet describe file                        -> docs for the type
