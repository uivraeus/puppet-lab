# @summary Minimal role: the baseline every machine gets.
#
# A role is a *business* name ("what is this box for?") and must ONLY
# include profiles. No parameters, no resources, no Hiera lookups.
class role::base {
  include profile::base
}
