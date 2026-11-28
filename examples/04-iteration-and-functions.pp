# 04 — Iteration with lambdas, and useful built-in functions.
# Run (needs stdlib, so point --modulepath at the r10k-installed modules):
#   lab/puppet.sh puppet apply --modulepath /lab/control-repo/modules /lab/examples/04-iteration-and-functions.pp
#
# Lambdas: |params| { body }  — the last expression is the return value.

$users = ['anna', 'bert', 'christina']

# each: do something per element (typically declare resources)
$users.each |String $u| {
  file { "/tmp/hello-${u}":
    ensure  => file,
    content => "Hi ${u}\n",
  }
}

# each with index
$users.each |Integer $i, String $u| {
  notice("${i}: ${u}")
}

# Hash iteration: |key, value|
$ports = { 'http' => 80, 'https' => 443, 'ssh' => 22 }
$ports.each |String $name, Integer $port| {
  notice("${name} -> ${port}")
}

# map / filter / reduce return NEW values (variables are immutable)
$upper    = $users.map |$u| { upcase($u) }
$long     = $users.filter |$u| { $u.length > 4 }   # .length works on strings, arrays, hashes
$total    = $ports.reduce(0) |$sum, $kv| { $sum + $kv[1] }
$web_only = $ports.filter |$k, $v| { $v in [80, 443] }

notice("map:    ${upper}")
notice("filter: ${long}")
notice("reduce: ${total}")
notice("hash filter: ${web_only}")

# Two call styles for any function:
notice(join($users, ', '))   # prefix
notice($users.join(', '))     # chained / method style

# A few functions you'll see everywhere:
notice(lookup('nonexistent::key', Optional[String], 'first', 'fallback-default'))  # Hiera
notice(stdlib::to_json_pretty({ 'a' => 1 }))     # from stdlib, a namespaced function
notice(sprintf('%05.1f', 3.14159))
notice(split('a,b,c', ','))
notice(dig({ 'a' => { 'b' => 'deep' } }, 'a', 'b'))
