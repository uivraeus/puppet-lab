# The same intent as 01, written the modern way. Runs on 7, 8 and 9.
#   lab/versions.sh all puppet apply examples/legacy/02-puppet8-style.pp

notice("os.family = ${facts['os']['family']}")
notice("os.name   = ${facts['os']['name']}")

# Optional fact: use dig() / getvar(), or test with 'in', never reference blindly.
if $facts.dig('some_custom_fact_nobody_set') {
  notice('never printed')
}
if 'some_custom_fact_nobody_set' in $facts {
  notice('never printed either')
}
