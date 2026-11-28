# 03 — Variables, data types, strings, conditionals, facts.
# Run:  lab/puppet.sh puppet apply /lab/examples/03-variables-types-conditionals.pp

# --- Variables ----------------------------------------------------------
# Start with $. They can be assigned ONCE per scope (immutable!).
$greeting = 'hello'
# $greeting = 'again'   # <- Error: Cannot reassign variable

# --- Data types -----------------------------------------------------------
$a_string  = 'single quotes: no interpolation, $greeting stays literal'
$a_string2 = "double quotes: interpolation -> ${greeting}"
$a_number  = 42
$a_float   = 3.14
$a_bool    = true
$an_undef  = undef
$an_array  = ['one', 'two', 'three']
$a_hash    = { 'name' => 'web', 'port' => 80 }

notice($a_string)            # notice() logs at compile time
notice($a_string2)
notice("Second element: ${an_array[1]}, port: ${a_hash['port']}")
notice("Type of a_hash: ${type($a_hash)}")

# Heredoc for multi-line text; @("END") interpolates, @(END) doesn't.
# The | marks the left margin to strip.
$text = @("END")
  Line one, greeting is ${greeting}
  Line two
  | END
notice($text)

# --- Facts -----------------------------------------------------------------
# Facts are gathered by Facter on the node before compilation.
# Always use the $facts hash (legacy top-scope $::osfamily style is deprecated).
notice("OS family: ${facts['os']['family']}, release: ${facts['os']['release']['major']}")
notice("Memory: ${facts['memory']['system']['total']}, CPUs: ${facts['processors']['count']}")

# --- Conditionals -----------------------------------------------------------
if $facts['os']['family'] == 'Debian' {
  notice('This is a Debian-like system')
} elsif $facts['os']['family'] in ['RedHat', 'Suse'] {
  notice('RPM based')
} else {
  notice('Something else')
}

unless $a_bool {
  notice('never printed')
}

# case: matches strings, regexes, data types, default
case $facts['os']['name'] {
  'Ubuntu', 'Debian': { $pkg_tool = 'apt' }
  /^(RedHat|CentOS|Rocky|AlmaLinux)$/: { $pkg_tool = 'dnf' }
  default: { $pkg_tool = 'unknown' }
}
notice("Package tool: ${pkg_tool}")

# selector: like case but RETURNS a value
$web_package = $facts['os']['family'] ? {
  'RedHat' => 'httpd',
  default  => 'apache2',
}
notice("Web package would be ${web_package}")

# Type matching with =~
if $a_number =~ Integer[0, 100] {
  notice('a_number is an Integer between 0 and 100')
}

# --- Common data types used in class parameters ---------------------------
#   String, String[1] (non-empty), Integer, Boolean, Array[String], Hash[String, Integer],
#   Optional[String] (may be undef), Enum['a','b'], Variant[String, Integer],
#   Stdlib::Absolutepath, Stdlib::Port (from stdlib), Struct[{...}]
