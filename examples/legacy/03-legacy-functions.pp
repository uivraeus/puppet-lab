# Old functions you'll meet in Puppet <= 7 era code, and their replacements.
#   lab/versions.sh all puppet apply examples/legacy/03-legacy-functions.pp

# hiera() / hiera_array() / hiera_hash() -> lookup()
$a = hiera('some::key', 'default-from-hiera()')
$b = lookup('some::key', String, 'first', 'default-from-lookup()')
notice("${a} / ${b}")

# create_resources() -> iteration + splat
$files = { '/tmp/legacy-a' => { 'content' => "a\n" } }
create_resources('file', $files)
$files2 = { '/tmp/modern-b' => { 'content' => "b\n" } }
$files2.each |$path, $attrs| {
  file { $path: * => $attrs }
}
