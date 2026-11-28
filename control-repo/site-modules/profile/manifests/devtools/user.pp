# @summary A developer account with a managed ~/.gitconfig.
#
# A *defined type* is a reusable "resource you write yourself" — unlike a
# class it can be declared many times, once per unique title ($title).
# File path follows the autoloader rule:
#   profile::devtools::user  ->  profile/manifests/devtools/user.pp
#
# @param editor  Default git editor.
define profile::devtools::user (
  String $editor = 'vim',
) {
  $home = "/home/${title}"

  user { $title:
    ensure     => present,
    managehome => true,
    shell      => '/bin/bash',
  }

  file { "${home}/.gitconfig":
    ensure  => file,
    owner   => $title,
    mode    => '0644',
    content => "[user]\n  name = ${title}\n[core]\n  editor = ${editor}\n",
    require => User[$title],
  }
}
