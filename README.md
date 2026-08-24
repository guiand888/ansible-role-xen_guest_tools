guiand888.xen_guest_tools
===

# Purpose
Ansible role to install and enable Xen guest tools on a host running as a Xen guest. It supports two install methods: the community-built Rust `xen-guest-agent` (default, guarded by a preflight reachability check on its pinned artifact), or the distro-packaged `xe-guest-utilities` tools, and gates all of its work on the host actually being detected as a Xen guest.

# Features
- Master `xen_guest_tools_enable` switch to disable the role entirely without removing it from a playbook.
- Two install methods selectable via `xen_guest_tools_method`: `rust` (the Rust-based `xen-guest-agent`, the default, with a preflight check that fails early if the pinned artifact has expired) or `distro` (packaged `xe-guest-utilities`).
- `distro` method: installs the distro package via `ansible.builtin.package` and starts the guest utilities service on RedHat family; installs the package on Debian family.
- `rust` method, RedHat family: downloads a prebuilt RPM via `ansible.builtin.get_url` and installs it with a single `ansible.builtin.package` task, which resolves the host's actual package manager automatically instead of hand-selecting between `yum` and `dnf`, then enables and starts `xen-guest-agent.service`.
- `rust` method, Debian family: adds a `[trusted=yes]` apt source for the upstream GitLab package registry, installs `xen-guest-agent`, then enables and starts the service.
- Gated on `ansible_facts['virtualization_type'] == 'xen'` and `ansible_facts['virtualization_role'] == 'guest'`, with an `xen_guest_tools_force_guest` override (default `false`) purely for exercising the task logic under `--check` on non-Xen dev/CI hosts; not a "run Xen tools on non-Xen hosts" feature.
- Every task uses check-mode-safe modules (`package`, `get_url`, `apt`, `copy`, `file`, `systemd`) — no raw `command`/`shell` calls.

# Instructions
## Required Variables
None.

## Optional Variables

- `xen_guest_tools_enable`: Master switch for the role. Defaults to `true`. Set to `false` to skip all tasks.
- `xen_guest_tools_method`: Install method, `distro` or `rust`. Defaults to `rust`, which now runs a preflight reachability check on the pinned artifact and fails early with an actionable message if it has expired.
- `xen_guest_tools_rust_agent_url`: URL of the Rust Xen Guest Agent RPM artifact, used only by the RedHat family branch of the `rust` method. Defaults to a pinned upstream GitLab CI job-artifact URL, which GitLab will eventually garbage-collect; override this once that URL 404s, or to target a different architecture/build.
- `xen_guest_tools_become`: Whether the role's own tasks request privilege escalation via `become`. Defaults to `true`. Privilege escalation is attempted at the connection layer as soon as `become: true` is set, even under `--check`, so this is exposed as a variable purely to let `tests/test.yml` set it `false` on a dev/CI host without passwordless sudo; leave it at the default in real deployments.
- `xen_guest_tools_force_guest`: Testability affordance only, defaults to `false`. Forces the Xen-guest detection gate open so `tests/test.yml` can exercise the `distro` method's tasks under `--check` on a non-Xen host; not a "run Xen tools on non-Xen hosts" feature.

## Example Playbook

```yaml
- hosts: all
  become: true
  roles:
    - role: guiand888.xen_guest_tools
      xen_guest_tools_method: rust
```

## Execution

No specific tags are required. Simply include the role in your playbook.

# Compatibility
- RHEL / CentOS / Rocky / Alma (EL 7, 8, 9)
- Fedora
- Debian (bullseye, bookworm)
- Ubuntu (focal, jammy, noble)

The `rust` method's RedHat family branch downloads an `x86_64` RPM artifact only; it is not usable on other architectures without overriding `xen_guest_tools_rust_agent_url` with an artifact built for that architecture.

# License
- AGPLv3

# Maintainers
Guillaume A.
  - Contact: [mail@guillaumea.fr](mailto:mail@guillaumea.fr)
  - Blog: https://blog.guillaumea.fr
