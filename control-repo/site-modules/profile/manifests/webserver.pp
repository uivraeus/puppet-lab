# @summary nginx serving one or more static sites.
#
# Wraps the Forge module puppet-nginx. Note how *we* decide what
# the module should do, and the data (sites, ports) lives in Hiera.
#
# @param sites           Hash of site name => { port, docroot, title }.
# @param manage_service  Whether Puppet should manage (start/enable) the nginx service.
class profile::webserver (
  Hash[String, Struct[{
    port    => Stdlib::Port,
    docroot => Stdlib::Absolutepath,
    title   => String,
  }]]     $sites,
  Boolean $manage_service = true,
) {
  class { 'nginx':
    manage_repo    => false,     # use the distro's nginx package, not nginx.org
                                 # (true would need the 'apt' module — a *soft* dependency
                                 # that r10k would NOT install for us)
    service_manage => $manage_service,
    server_purge   => true,      # remove site configs Puppet doesn't know about
    confd_purge    => true,
  }

  $sites.each |String $name, Hash $site| {
    file { $site['docroot']:
      ensure => directory,
      owner  => 'www-data',
      group  => 'www-data',
      mode   => '0755',
    }

    file { "${site['docroot']}/index.html":
      ensure  => file,
      content => epp('profile/index.html.epp', { 'title' => $site['title'], 'name' => $name }),
    }

    nginx::resource::server { $name:
      listen_port => $site['port'],
      www_root    => $site['docroot'],
      require     => File[$site['docroot']],
    }
  }
}
