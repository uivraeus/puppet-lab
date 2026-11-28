# Code written the way a lot of Puppet <= 7 era code looks.
# It runs on Puppet 7, and FAILS on Puppet 8 / OpenVox 8 / 9 with default settings.
#
#   lab/versions.sh all puppet apply examples/legacy/01-puppet7-style.pp
#   lab/versions.sh 8 puppet apply --include_legacy_facts --no-strict_variables --strict=warning examples/legacy/01-puppet7-style.pp

# (1) Legacy top-scope facts. Removed by default in Puppet 8
#     (include_legacy_facts = false). Modern: $facts['os']['family']
notice("legacy fact osfamily = ${::osfamily}")
notice("legacy fact operatingsystem = ${operatingsystem}")

# (2) Referencing a variable that was never set. Puppet 7: silently undef
#     (strict_variables = false). Puppet 8: compile error (strict_variables = true).
if $::some_custom_fact_nobody_set {
  notice('never printed')
}

# (3) The structured facts hash works on ALL versions (since Puppet 4/Facter 3).
notice("modern fact os.family = ${facts['os']['family']}")
