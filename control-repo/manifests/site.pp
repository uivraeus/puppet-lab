# The main manifest: the entry point Puppet evaluates for every node.
#
# Convention (roles & profiles): each node gets EXACTLY ONE role, and
# site.pp contains as little logic as possible.
#
# In production the role usually comes from a trusted fact baked into the
# node's certificate ($trusted['extensions']['pp_role']) so a node can't lie
# about what it is. In this lab we use a plain fact: FACTER_role=webserver.

node default {
  # pick() (from stdlib) returns the first value that is not undef or ''.
  $role = pick($facts['role'], 'base')
  include "role::${role}"
}

# You may also see node blocks matched by name. Works, but scales poorly:
#
# node 'web01.example.com', /^web\d+\./ {
#   include role::webserver
# }
