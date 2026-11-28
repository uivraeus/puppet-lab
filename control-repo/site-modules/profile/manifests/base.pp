# @summary Baseline configuration applied to every node.
#
# A profile is a *technology* wrapper: it glues component modules
# (from the Forge / Puppetfile) together with site-specific data.
# Its parameters are filled automatically from Hiera, using the keys
# profile::base::packages, profile::base::motd_message, ... (see data/).
#
# @param packages      Packages every node should have.
# @param motd_message  Text placed in /etc/motd.
# @param admin_users   Hash of local admin accounts to create.
# @param app_settings  Settings for /etc/lab/app.ini, as { section => { key => value } }.
class profile::base (
  Array[String[1]]             $packages,
  String                       $motd_message,
  Hash[String, Hash]           $admin_users  = {},
  Hash[String, Hash[String, Scalar]] $app_settings = {},
) {
  # --- Packages ---------------------------------------------------------
  # stdlib's stdlib::ensure_packages avoids "duplicate declaration" errors
  # if another profile also wants e.g. 'curl'.
  stdlib::ensure_packages($packages)

  # --- A file built from a template --------------------------------------
  file { '/etc/motd':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('profile/motd.epp', {
      'message' => $motd_message,
      'role'    => pick($facts['role'], 'base'),   # pick(): first non-empty value (stdlib)
    }),
  }

  # --- Users: iterate over a Hash from Hiera ------------------------------
  $admin_users.each |String $username, Hash $attrs| {
    user { $username:
      ensure     => present,
      managehome => true,
      shell      => '/bin/bash',
      *          => $attrs,        # "splat": merge remaining attributes from data
    }
  }

  # --- INI settings via a resource type from the inifile module ----------
  file { ['/etc/lab']:
    ensure => directory,
    mode   => '0755',
  }

  $app_settings.each |String $section, Hash $kv| {
    $kv.each |String $key, Scalar $value| {
      ini_setting { "app.ini ${section}/${key}":
        ensure  => present,
        path    => '/etc/lab/app.ini',
        section => $section,
        setting => $key,
        value   => String($value),
        require => File['/etc/lab'],
      }
    }
  }
}
