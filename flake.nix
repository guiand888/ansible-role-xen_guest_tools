{
  description = "guiand888 Ansible role dev toolchain";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };

        # The full `ansible` bundle, not bare `ansible-core`: several roles
        # in this family (system_swap, zram_optimization_vm, system_firewall,
        # ssh_keys, swapiness) use ansible.posix and/or community.general
        # modules, and ansible-core alone does not ship them. Declaring the
        # full bundle here makes that resolution deliberate rather than an
        # accident of some other package's transitive closure (verified: on
        # a bare ansible-core shell, ansible.posix was reachable ONLY because
        # nixpkgs' ansible-lint happens to depend on the full ansible
        # collection set for its own schema/doc data — not something to rely
        # on). Deliberately NOT the full ansible-gafr toolchain otherwise: no
        # openstacksdk/docker/netaddr/websocket-client/age/sops — none of
        # those are used by a standalone role repo.
        pythonForAnsible = pkgs.python3.withPackages (ps: with ps; [
          ansible
          jmespath
        ]);
      in
      {
        devShells.default = pkgs.mkShell {
          name = "ansible-role";

          packages = [
            pythonForAnsible
            pkgs.ansible-lint
            pkgs.yamllint
            pkgs.pre-commit
            pkgs.gitleaks
          ];

          shellHook = ''
            # Several ANSIBLE_* env vars take precedence over ansible.cfg and
            # have been found set in Guillaume's shell pointing at stale/
            # renamed paths (e.g. ANSIBLE_ROLES_PATH -> a path that no longer
            # exists) — unset them here so the repo behaves the same
            # regardless of the calling shell's history. No ANSIBLE_CONFIG
            # export here: unlike ansible-gafr this is a role repo, not a
            # playbook/inventory repo, and ansible.cfg's `roles_path` is what
            # lets tests/test.yml resolve `guiand888.<name>` against this
            # checkout — see tests/test.yml and ansible.cfg.
            unset ANSIBLE_ROLES_PATH ANSIBLE_INVENTORY ANSIBLE_COLLECTIONS_PATH
            echo "ansible role dev shell: $(ansible --version | head -n1)"
          '';
        };
      });
}
