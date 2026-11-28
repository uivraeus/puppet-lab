# 8. Versions in the wild: Puppet 7, 8, 9 and OpenVox

The rest of this guide teaches modern Puppet 8 style. Real organisations run
whatever they last upgraded to, and since the 2024 licence change many have
stopped upgrading. This chapter covers which versions you'll meet, what differs
between them, and how to tell which one you're looking at.

## Timeline

```mermaid
timeline
    title Puppet major versions (dates approximate)
    2015 : Puppet 4 - the modern language (data types, iteration, $facts)
    2017 : Puppet 5 - Hiera 5 becomes the norm (introduced in 4.9)
    2018 : Puppet 6 - many types moved to bundled "core modules"
    2020 : Puppet 7 - Ruby 2.7, Facter 4
    2023 : Puppet 8 - Ruby 3.2, strict mode on, legacy facts off
    Oct 2024 : Puppet 8.10.0 - last public open-source release
    2025 : Puppet Core 8.11+ (Perforce, proprietary binaries) : OpenVox 8 (community fork, Apache 2.0) : Puppet 7 end of life
    Autumn 2026 : Puppet Core 9 and OpenVox 9 - Ruby 4.0
```

## What you'll meet

| Version | How common | Why it's there |
|---|---|---|
| **Puppet 7.x** | very common | 7 → 8 needs code fixes (see below); the licence change removed the push to upgrade |
| **Puppet 8.10.0** | common | upgraded to 8, then froze at the last open-source release |
| **OpenVox 8.x / 9.x** | growing | chose to stay free *and* maintained. 8.10 → OpenVox 8 is mostly a package/repo swap. |
| **Puppet Core 8/9, Puppet Enterprise** | paying customers | not affected by the licence change |
| **Puppet 5/6, sometimes 3** | legacy corners | Puppet 3 predates the modern language and reads very differently |

Puppet 7 and open-source Puppet 8 are both end of life according to Perforce.
They get no security fixes and no packages for new OS releases.

## What changed, as it affects reading code

| Version | Changes that show up in code / config |
|---|---|
| **4** | the modern language: data types, `each`/`map`, `$facts[...]`, EPP. Code without these is Puppet 3 style. |
| **5** | Hiera 5 (`hiera.yaml` with `version: 5`, environment + module data layers); `lookup()` replaces `hiera()` |
| **6** | types like `cron`, `mount`, `host`, `augeas` moved to bundled core modules (usage unchanged) |
| **7** | Ruby 2.7; Facter 4. Mostly compatible with 6 code. |
| **8** | Ruby 3.2; **`include_legacy_facts = false`** (`$::osfamily` etc. gone); **`strict_variables = true`** (unknown variable = error); `strict = error` |
| **9** (Core & OpenVox) | Ruby 4.0; PSON removed; more OS platforms dropped. The language is essentially unchanged from 8. OpenVox says the deprecated `hiera()` functions still warn in 9 and are removed in 10. |

**7 → 8 is where shops get stuck.** It is the first upgrade in years that breaks
ordinary manifests, and mostly through those two settings.

## Hands-on: the same code on 7, 8 and 9

`lab/versions.sh` runs Puppet 7.34.0, Puppet 8.10.0 (the last open-source
releases of each) and OpenVox 9.5.0 side by side. It builds the images from
RubyGems the first time you use them.

### 1. Code from the Puppet 7 era breaks on 8

```bash
lab/versions.sh all puppet apply examples/legacy/01-puppet7-style.pp
```

```text
################ Puppet 7 ################
Notice: legacy fact osfamily = Debian
Notice: legacy fact operatingsystem = Debian
Warning: Unknown variable: '::some_custom_fact_nobody_set'.     ← only a warning
Notice: modern fact os.family = Debian
################ Puppet 8 ################
Error: Evaluation Error: Unknown variable: '::osfamily'.          ← hard failure
################ OpenVox 9 ################
Error: Evaluation Error: Unknown variable: '::osfamily'.
```

The modern rewrite, [02-puppet8-style.pp](../examples/legacy/02-puppet8-style.pp),
runs on all three.

### 2. The migration settings

Puppet 8 and 9 can be switched back to Puppet 7 behaviour. Teams set these during
a migration and then remove them one by one:

```bash
lab/versions.sh 8 puppet apply --include_legacy_facts --no-strict_variables --strict=warning \
  examples/legacy/01-puppet7-style.pp      # runs like Puppet 7 again
```

In a real setup they go in `puppet.conf` on the server, and `include_legacy_facts` on the agents too:

```ini
[main]
include_legacy_facts = true    # temporary: re-enable $::osfamily etc.
strict_variables     = false   # temporary
strict               = warning # temporary
```

**When you read a Puppet 8 setup, check `puppet.conf` for these.** If they're set,
the code may be Puppet 7 style even though the version number says 8.

### 3. Deprecated functions still work, with a warning

```bash
lab/versions.sh all puppet apply examples/legacy/03-legacy-functions.pp
```

`hiera()` and `create_resources()` still work on 7, 8 and 9. `hiera()` prints a
deprecation warning, and OpenVox plans to remove it in 10.

### 4. The control repo, with current vs Puppet 7-era modules

```bash
lab/versions.sh all control-repo webserver                     # modules from control-repo/Puppetfile
lab/versions.sh all control-repo webserver --modules=puppet7   # modules from lab/versions/Puppetfile.puppet7
```

These compile and noop-apply the real control repo for `web01`. Both module sets
compile on all three versions, which leads to the next point.

## Module compatibility: the slow drift

Every Forge module declares which Puppet versions it supports in `metadata.json`.
This table is from the Forge in November 2026:

| Module | Latest | Latest declares | Newest declaring Puppet 7 |
|---|---|---|---|
| puppetlabs-stdlib | 10.2.0 | puppet ≥ 8 < 10 | 9.7.0 (Dec 2024) |
| puppetlabs-concat | 10.1.0 | puppet ≥ 8 < 10 | 9.1.0 (Dec 2024) |
| puppetlabs-inifile | 6.6.1 | puppet ≥ 8 < 10 | 6.2.0 (Dec 2024) |
| puppetlabs-apt | 11.5.0 | puppet ≥ 8 < 10 | 10.0.1 (Jan 2025) |
| puppet-nginx (Vox Pupuli) | 8.4.0 | **openvox** ≥ 8.19 < 9 | 7.0.1 (Jun 2025) |

Three things to take from this:

1. **A Puppet 7 shop's Puppetfile freezes around late 2024 / early 2025.** See
   [Puppetfile.puppet7](../lab/versions/Puppetfile.puppet7). Old pins in a Puppetfile
   often tell you the Puppet version before you've seen any server.
2. **Nothing enforces these requirements.** r10k doesn't check them, and neither does
   the compiler. That's why everything in experiment 4 compiled. A module "unsupported"
   on your version usually works, until a code path uses something newer. "It still
   works on 7" can go on for years, then fail at an awkward moment.
3. **Vox Pupuli modules now declare `openvox`, not `puppet`.** They're tested
   against OpenVox only. Recent puppetlabs modules allow `< 10`, so they cover
   9 already. `puppet-nginx` 8.4.0 says `< 9` even though it compiled on OpenVox 9 here.

## How to tell which version you're looking at

**On a machine:**

```bash
puppet --version                              # 7.x | 8.10.0 | 8.11+ / 9.x
dpkg -l | grep -E 'puppet-agent|openvox'      # package: puppet-agent (Perforce) vs openvox-agent
rpm -qa | grep -E 'puppet-agent|openvox'
ls /etc/apt/sources.list.d/ /etc/yum.repos.d/ # apt.puppet.com / yum.puppet.com vs apt.voxpupuli.org / yum.voxpupuli.org
puppet config print include_legacy_facts strict_variables strict   # migration settings?
```

Version numbers alone can be ambiguous. `8.11`+ is either Puppet Core or OpenVox,
and the package name tells you which.

**In a control repo, with no access to machines:**

- **Puppetfile pins**: compare them with the table above.
- **CI config** (`Gemfile`, `.gitlab-ci.yml`, `.github/workflows/`, `.fixtures.yml`):
  usually pins `gem 'puppet', '~> 7.0'` or `gem 'openvox'` explicitly. This is the most direct clue.
- **Code style**: `$::osfamily`, `hiera()`, `validate_*`, `params.pp` mean pre-8 code (or 8 with
  the migration settings above).
- **`hiera.yaml`** with `version: 3` or `:backends:` means very old (Puppet 3/4 era).

## Exercises

1. Fix [01-puppet7-style.pp](../examples/legacy/01-puppet7-style.pp) so it runs on 8
   without any of the compatibility flags. Check with `lab/versions.sh all puppet apply ...`.
2. Find the custom fact behind OpenVox 9's `Facter::Util::Resolution.which is deprecated`
   warning in experiment 4 (`--modules=puppet7`). Hint: `grep -rn Resolution.which lab/.work/modules-puppet7/*/lib`.
   Which module version fixes it?
3. Take `examples/04-iteration-and-functions.pp` and run it on all three versions. Does it need
   stdlib on 7? (`lab/versions.sh all puppet apply --modulepath control-repo/modules examples/04-iteration-and-functions.pp`)
4. If you have access to a real Puppet setup, run the "how to tell" checklist on it.

---
Back to the [README](../README.md)
