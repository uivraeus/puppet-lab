# Future improvements

- **Persist the role as an external fact in node containers.** `lab/apply.sh` sets the
  role only for one run (`FACTER_role=...`), so commands run via `lab/shell.sh` (e.g.
  `puppet lookup --explain`) don't see it, and the `role/%{facts.role}.yaml` level is
  silently skipped. Have `apply.sh` write `/etc/puppetlabs/facter/facts.d/role.txt`
  (`role=devbox`) in the container instead. That's also closer to how roles are often
  assigned in real setups. Update docs 4 and 5 and the README to match.
