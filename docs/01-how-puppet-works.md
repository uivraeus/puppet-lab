# 1. How Puppet works: the mental model

Before syntax, get the model right. Most confusion when reading Puppet code comes
from thinking of it as a script. It isn't one.

## Declarative, not imperative

A shell script says **how** ("run `apt-get install nginx`, then copy this file").
Puppet code says **what the end state should be** ("package nginx is installed, file
`/etc/nginx/nginx.conf` has this content, service nginx is running").

Puppet compares that desired state with the real state of the machine and changes
only what differs. As a result:

- **Idempotent**: running it 1 or 100 times gives the same result. A second run reports "no changes".
- **Drift correction**: if someone edits a managed file by hand, the next run puts it back.
- **Order is not top-to-bottom by default.** Puppet builds a *graph* of resources and
  applies it according to declared dependencies (see [example 02](../examples/02-ordering-and-notifications.pp)).

## The vocabulary

| Term | Meaning |
|---|---|
| **Resource** | One thing on a system: a file, a package, a service, a user... The atom of Puppet. |
| **Resource type** | The kind of resource (`file`, `package`, `service`, `user`, `exec`, plus types modules add, such as `ini_setting`). |
| **Provider** | The backend that implements a type on a given OS (`package` uses `apt`, `dnf`, `pip`...). Usually picked automatically. |
| **Manifest** | A `.pp` file containing Puppet code. |
| **Class** | A named block of resources, applied at most once per node. |
| **Defined type** | A reusable resource-like block you can declare many times. |
| **Module** | A directory with a fixed layout that holds classes, defined types, templates, files, facts, functions... It's the unit of reuse and distribution. |
| **Facts** | Data about the node gathered by **Facter** *before* compilation (OS, IPs, memory, hostname...). Available as `$facts`. |
| **Hiera** | Puppet's key/value data lookup system. It keeps *data* (ports, package lists, users) out of *code*. |
| **Catalog** | The compiled result: a list of every resource for one specific node, with their relationships. No logic left, only desired state. |
| **Environment** | An isolated set of code (modules + manifests + Hiera data), e.g. `production`, `development`. With r10k, one git branch becomes one environment. |
| **Node** | A machine managed by Puppet. Identified by its **certname** (usually its FQDN). |
| **Forge** | [forge.puppet.com](https://forge.puppet.com): the public registry of modules. |

## What happens during a Puppet run

```mermaid
sequenceDiagram
    autonumber
    participant N as Node (agent)
    participant F as Facter
    participant C as Compiler (server, or local for `puppet apply`)
    participant H as Hiera
    N->>F: gather facts
    F-->>N: os, networking, memory, custom facts...
    N->>C: request catalog (send facts + certname)
    C->>C: pick environment, load site.pp
    C->>C: evaluate classes (roles/profiles/modules)
    C->>H: lookup class parameters & data
    H-->>C: values from the hierarchy
    C-->>N: catalog (resources + dependency graph)
    N->>N: for each resource: compare actual vs desired
    N->>N: change only what differs, fire refresh events
    N->>C: send report (what changed / failed)
```

Two consequences people often miss:

1. **All Puppet language logic (`if`, `case`, functions, Hiera lookups) runs at compile
   time**, before anything happens on the node. A function like `file()` or `epp()`
   runs where the catalog is compiled. On a server setup that means *the server*, not the node.
2. **Facts are the only input from the node.** If you want a decision made "based on
   the machine", it must be a fact.

## `puppet apply` vs agent/server

This tutorial doesn't focus on infrastructure and the difference between an "apply" here and what happens in an actual scenario with agents and a server doesn't matter. The
*code* is identical in both modes. Only the location of the compile step changes:

```mermaid
flowchart LR
  subgraph apply["puppet apply (this lab)"]
    direction LR
    A1[code on the node] --> A2[compile locally] --> A3[apply locally]
  end
  subgraph agent["agent / server (typical production)"]
    direction LR
    B1[code on Puppet server<br/>deployed by r10k] --> B2[server compiles<br/>catalog per node] -->|HTTPS| B3[agent applies<br/>every 30 min]
  end
```

This lab uses `puppet apply` inside Docker containers. Everything you learn applies
directly to agent/server setups.

## Free Puppet in 2025–2026: Puppet vs OpenVox

Worth knowing, because it affects which packages and images you'll see referenced:

- **Puppet** (by Perforce, formerly Puppet Inc.) was open source for years. In late 2024
  Perforce announced that new open-source builds would no longer be published publicly.
  Free binaries now come as "Puppet Core" under a developer license with limits.
- **OpenVox** is the community fork, maintained by [Vox Pupuli](https://voxpupuli.org)
  (the same community behind many popular Forge modules, e.g. `puppet-nginx`).
  It is a drop-in replacement: same language, same commands (`puppet`, `facter`),
  same paths (`/etc/puppetlabs/...`), same modules. **OpenVox 8 ≈ Puppet 8.**
- **Version 9** of both (Puppet Core 9 and OpenVox 9) came out in autumn 2026. It mostly
  changes Ruby (to 4.0) and platform support; the language is essentially that of 8.
- **r10k** has always been a separate open-source tool (Vox Pupuli maintains it) and works with both.
- *Enterprise-only* things you may see mentioned and can ignore: **Code Manager** (PE's
  wrapper around r10k), the PE console, `pe_*` classes, and "Bolt"/"Relay" integrations with PE.

This lab uses the `ghcr.io/openvoxproject/openvoxagent` image (OpenVox 8.x) and
`ghcr.io/voxpupuli/r10k`. [Doc 8](08-versions-in-the-wild.md) adds Puppet 7.34, Puppet 8.10
and OpenVox 9 side by side, because those are the versions you'll meet in real organisations.

> **Version tip when reading old code:** Puppet 3 → 4 was a huge language change
> (the "future parser" became the default: data types, iteration, `$facts`). Code with
> `$::osfamily`, `hiera()`, `create_resources()`, `params.pp`, or `validate_string()` is
> older style. It often still works on Puppet 7, but `$::osfamily`-style facts fail on 8 by default. See
> [doc 7](07-conventions-and-reading-code.md#legacy-patterns-youll-meet) and [doc 8](08-versions-in-the-wild.md).

## Try it

```bash
lab/puppet.sh facter os                          # facts about the container
lab/puppet.sh facter networking.fqdn memory.system.total
lab/puppet.sh puppet resource user root          # actual state, rendered as Puppet code
lab/puppet.sh puppet resource package --param ensure | head -30
lab/puppet.sh puppet describe --list             # all available resource types
lab/puppet.sh puppet describe package            # docs for one type
```

`puppet resource` is underrated. It shows how Puppet *sees* a system, and it is the
fastest way to learn which attributes a type has.

---
Next: [2. The language](02-language.md)
