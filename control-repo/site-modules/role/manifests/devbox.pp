# @summary A developer workstation.
class role::devbox {
  include profile::base
  include profile::devtools
}
