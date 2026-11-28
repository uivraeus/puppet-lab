# @summary A web server serving the company site.
class role::webserver {
  include profile::base
  include profile::webserver
}
