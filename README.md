guiand888.xen_guest_tools
===

# Purpose
Ansible role to install and enable Xen guest tools on a host running as a Xen guest. It supports two install methods: the distro-packaged `xe-guest-utilities` tools (default), or the community-built Rust `xen-guest-agent`, and gates all of its work on the host actually being detected as a Xen guest.

# Features
- Master `xen_guest_tools_enable` switch to disable the role entirely without removing it from a playbook.
- Two install methods selectable via `xen_guest_tools_method`: `distro` (packaged `xe-guest-utilities`, the default) or `rust` (the Rust-based `xen-guest-agent`).
- `distro` method: installs the distro package via `ansible.builtin.package` and starts the guest utilities service on RedHat family; installs the package on Debian family.
- `rust` method, RedHat family: downloads a prebuilt RPM via `ansible.builtin.get_url` and installs it with a single `ansible.builtin.package` task (see Provenance for why this no longer needs a yum/dnf split), then enables and starts `xen-guest-agent.service`.
- `rust` method, Debian family: adds a `[trusted=yes]` apt source for the upstream GitLab package registry, installs `xen-guest-agent`, then enables and starts the service.
- Gated on `ansible_facts['virtualization_type'] == 'xen'` and `ansible_facts['virtualization_role'] == 'guest'`, with an `xen_guest_tools_force_guest` override for testing (see Provenance).
- Every task uses check-mode-safe modules (`package`, `get_url`, `apt`, `copy`, `file`, `systemd`) — no raw `command`/`shell` calls.

# Instructions
## Required Variables
None.

## Optional Variables

- `xen_guest_tools_enable`: Master switch for the role. Defaults to `true`. Set to `false` to skip all tasks.
- `xen_guest_tools_method`: Install method, `distro` or `rust`. Defaults to `distro`.
- `xen_guest_tools_rust_agent_url`: URL of the Rust Xen Guest Agent RPM artifact, used only by the RedHat family branch of the `rust` method. Defaults to the hardcoded upstream GitLab CI job-artifact URL from the harvested source. See Provenance for why this is overridable rather than "fixed".
- `xen_guest_tools_become`: Whether the role's own tasks request privilege escalation via `become`. Defaults to `true`, matching the harvested source unchanged out of the box. See Provenance.
- `xen_guest_tools_force_guest`: Testability affordance only, defaults to `false`. See Provenance.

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

# Provenance

This role was extracted from `server_sysconfig`'s task files, not the `guiand888/system_baseline` collection:

- `tasks/system_xen_tools.ansible.yml` (34 lines, 2 blocks, 5 named tasks) — the source for this role's `tasks/distro_install.ansible.yml`. Installs the distro-packaged `xe-guest-utilities`/`xe-guest-utilities-latest` tools via `ansible.builtin.package` and starts the guest utilities service via `ansible.builtin.systemd` on RedHat family; installs the package only (no service start) on Debian family, per the source's own comment that starting it there is "not required". Both blocks use `become: true` / `become_method: ansible.builtin.sudo` explicitly in the source; this role carries `become_method: ansible.builtin.sudo` through as a literal, and preserves `become: true` as the *default* behaviour via the new `xen_guest_tools_become` variable (see fix 5 below) rather than hardcoding it, since escalation is attempted at the connection layer even under `--check`.
- `tasks/system_xen_tools_rust.ansible.yml` (87 lines, 3 blocks, 17 named tasks) — the source for this role's `tasks/rust_install.ansible.yml`. Installs the Rust-based `xen-guest-agent` instead of the distro package: RHEL major version <8 via `ansible.builtin.yum`, RHEL major version >=8 via `ansible.builtin.dnf`, and Debian via a `[trusted=yes]` apt source list entry plus `ansible.builtin.apt`/`ansible.builtin.package`.

Both source files already gated on `ansible_facts['virtualization_type']`, `ansible_facts['virtualization_role']`, `ansible_facts['os_family']`, and (rust method only) `ansible_facts['distribution_major_version']` using the namespaced fact form, not bare facts — no bare-fact fix was needed here.

Fixes made relative to the harvested source:

1. **RHEL version-split deduplication.** The source split the `rust` method's RedHat family logic into two ~95%-identical blocks distinguished only by RHEL major version, so that one could call `ansible.builtin.yum` and the other `ansible.builtin.dnf` on the very same downloaded RPM path — same URL, same package-removal step, same service enable/start, same everything else. This role collapses both into a single block gated only on `ansible_facts['os_family'] == 'RedHat'`, installing the downloaded RPM with `ansible.builtin.package` instead of hand-selecting the backend module. `package` resolves the host's actual package manager from the `pkg_mgr` fact (`yum` on EL7 and earlier, `dnf` on EL8+) and dispatches to it automatically, including passing through the RPM-specific `disable_gpg_check` argument to whichever backend is selected — so the major-version branch is no longer needed as a code path at all. `distribution_major_version` is consequently unused in this role.
2. **Hardcoded CI job-artifact URL, parameterised, not "fixed".** The source hardcodes `https://gitlab.com/xen-project/xen-guest-agent/-/jobs/6041686376/artifacts/raw/RPMS/x86_64/xen-guest-agent-0.4.0-0.fc37.x86_64.rpm` — a URL pinned to one specific GitLab CI job ID, one specific build (`0.4.0-0.fc37`), and `x86_64` only. GitLab garbage-collects old job artifacts, so this URL will eventually 404, and there is no ongoing "latest" URL to substitute that isn't itself another point-in-time job link. This role exposes it as `xen_guest_tools_rust_agent_url`, defaulting to the exact same URL so out-of-box behaviour is unchanged, letting a caller override it once the URL rots or to target a different architecture/build. Solving URL rot itself (e.g. resolving a "latest" artifact dynamically) is out of scope for this workstream; a documented, overridable default is the intended level of fix.
3. **`[trusted=yes]` apt source, documented, not silently fixed.** The Debian branch of the `rust` method adds an apt source with `[trusted=yes]`, which disables GPG signature verification for that repository. This is inherited from the harvested source unchanged. There is no GPG key published for this artifact as far as this task's scope goes, so inventing one to "fix" this would not be honest; instead this is called out here and in Features/Compatibility as an accepted security limitation specific to the `rust` install method. Prefer the `distro` method where GPG-verified distro packages are an option.
4. **`xen_guest_tools_force_guest` (new variable, not present in either source).** Both source files gate every task on the host being detected as an actual Xen guest, which is correct for production but means a non-Xen dev/CI host can never exercise the task logic under `--check` — the gate always skips everything and the check-mode run passes vacuously. This role adds `xen_guest_tools_force_guest` (default `false`, preserving the original gating exactly on real hosts) purely so `tests/test.yml` can set it `true` and force the gate open, letting `--check` genuinely run the `distro` method's tasks and prove they execute rather than skip. It is not a "run Xen tools on non-Xen hosts" feature and should not be set outside of testing.
5. **`xen_guest_tools_become` (new variable, not present in either source).** The source hardcodes `become: true` on the `distro` method's blocks. Privilege escalation is attempted at the connection layer as soon as `become: true` is set, regardless of check mode — it is not skipped just because a task's module would only simulate a change — so on a dev/CI host without passwordless sudo, a hardcoded `become: true` blocks `--check` entirely rather than letting it exercise the task logic. This role templates `become` on `xen_guest_tools_become` (default `true`, identical to the source's hardcoded behaviour out of the box) purely so `tests/test.yml` can set it `false` and let `--check` run to completion on such a host. Leave it at the default in real deployments.

Note on `meta/main.yml`: a `version:` key in `galaxy_info` is rejected by ansible-lint's production-profile schema check (`schema[meta]`, not skippable — `Additional properties are not allowed ('version' was unexpected)`), consistent with the pilot role's finding. Role versioning is tracked via git tags instead; this release corresponds to `v1.0.0`.

No `handlers/main.yml` is included: neither install method's service-enable/start step is driven by a preceding config-file change that would warrant a notify/handler restart pattern — the Debian `rust` branch's apt-source `copy` task affects package availability, not the running service's configuration, so a direct `systemd` task (idempotent on repeated runs) is sufficient and matches both source files' structure.
