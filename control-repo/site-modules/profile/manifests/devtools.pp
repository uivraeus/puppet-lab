# @summary Tools for developers, plus a dotfile for each developer.
#
# @param packages    Extra packages.
# @param developers  List of usernames to create, each gets a .gitconfig.
class profile::devtools (
  Array[String[1]] $packages   = [],
  Array[String[1]] $developers = [],
) {
  stdlib::ensure_packages($packages)

  $developers.each |$dev| {
    profile::devtools::user { $dev: }   # a *defined type* — see devtools/user.pp
  }
}
