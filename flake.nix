{
  description = "tmd — a high-performance differentiable molecular dynamics engine";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    git-hooks.url = "github:cachix/git-hooks.nix";
    git-hooks.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      flake-utils,
      git-hooks,
      nixpkgs,
    }:
    flake-utils.lib.eachSystem
      (with flake-utils.lib.system; [
        x86_64-linux
        x86_64-darwin
      ])
      (
        system:
        let
          inherit (nixpkgs) lib;

          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfreePredicate =
              pkg:
              let
                name = lib.getName pkg;
              in
              lib.hasPrefix "cuda_" name
              || builtins.elem name [
                "cudnn"
                "libcublas"
                "libcufft"
                "libcurand"
                "libcusolver"
                "libcusparse"
                "libnvjitlink"
                "nvidia"
              ];
            overlays = [ (import ./overlay.nix { tmdSrc = self; }) ];
          };

          python3 = pkgs.python3;
        in
        {
          packages = {
            default = self.packages.${system}.python;

            python = python3.withPackages (ps: [ ps.tmd ]);
          }
          // lib.optionalAttrs pkgs.stdenv.isLinux {

            dockerImage = lib.makeOverridable pkgs.dockerTools.buildLayeredImage {
              name = "tmd";
              contents = [
                self.packages.${system}.python
                pkgs.bash
                pkgs.coreutils
              ];

              config.Env = [
                "LD_LIBRARY_PATH=/usr/lib64/"
                "NVIDIA_DRIVER_CAPABILITIES=compute,utility"
                "NVIDIA_VISIBLE_DEVICES=all"
                "NVIDIA_REQUIRE_CUDA=cuda>=${lib.versions.majorMinor pkgs.cudaPackages.cuda_cudart.version}"
              ];
            };
          };

          devShells.default =
            pkgs.mkShell.override
              (lib.optionalAttrs pkgs.stdenv.isLinux { stdenv = pkgs.cudaPackages.backendStdenv; })
              {
                inputsFrom = [ python3.pkgs.tmd ];
                packages = [
                  (python3.withPackages (
                    ps:
                    (with ps.tmd.optional-dependencies; dev ++ test)
                    ++ (with ps; [
                      pytest-resource-usage
                    ])
                  ))
                ]
                ++ self.checks.${system}.pre-commit-check.enabledPackages
                ++ lib.optionals pkgs.stdenv.isLinux [
                  pkgs.cudaPackages.cuda_gdb
                  pkgs.cudaPackages.cuda_sanitizer_api
                ];

                shellHook =
                  self.checks.${system}.pre-commit-check.shellHook
                  + lib.optionalString pkgs.stdenv.isLinux ''
                    export LD_LIBRARY_PATH="${pkgs.addDriverRunpath.driverLink}/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
                  '';
              };

          checks = {
            pre-commit-check = git-hooks.lib.${system}.run {
              src = ./.;

              excludes = [
                "\\.pdb$"
                "\\.sdf$"
                "\\.proto$"
                "\\.xml$"
                "/vendored/"
                "^tmd/ff/params/"
                "^tmd/_vendored/"
                "^tmd/lib/custom_ops\\.pyi$"
              ];

              hooks = {
                check-yaml = {
                  enable = true;
                  name = "check yaml";
                  description = "checks yaml files for parseable syntax.";
                  entry = "${python3.pkgs.pre-commit-hooks}/bin/check-yaml";
                  types = [ "yaml" ];
                };

                clang-format = {
                  enable = true;
                  files = "^tmd/cpp/src/";
                  types_or = [
                    "c"
                    "c++"
                    "cuda"
                  ];
                };

                end-of-file-fixer = {
                  enable = true;
                  name = "fix end of files";
                  description = "ensures that a file is either empty, or ends with one newline.";
                  entry = "${python3.pkgs.pre-commit-hooks}/bin/end-of-file-fixer";
                  types = [ "text" ];
                };

                mypy = {
                  enable = true;
                  settings.binPath =
                    let
                      python = python3.withPackages (
                        ps:
                        ps.tmd.optional-dependencies.dev
                        ++ (with ps; [
                          jax
                          numpy
                          scipy
                          matplotlib
                        ])
                      );
                    in
                    "${python}/bin/mypy";
                  args = [
                    "--ignore-missing-imports"
                    "--scripts-are-modules"
                  ];
                  require_serial = true;
                  excludes = [
                    "^tmd/lib/custom_ops\\.py$"
                    "^tmd/_vendored"
                  ];
                };

                nixfmt.enable = true;

                ruff.enable = true;

                ruff-format.enable = true;

                trailing-whitespace = {
                  enable = true;
                  name = "trim trailing whitespace";
                  description = "trims trailing whitespace.";
                  entry = "${python3.pkgs.pre-commit-hooks}/bin/trailing-whitespace-fixer";
                  types = [ "text" ];
                };

                verify-typing-stubs = {
                  enable = true;
                  name = "verify typing stubs";
                  entry = lib.getExe pkgs.gnumake;
                  args = [ "build" ];
                  language = "system";
                  pass_filenames = false;
                  files = "^tmd/cpp/src/wrap_kernels\\.cpp$";
                };
              };
            };
          };
        }
      )
    // {
      overlays.default = import ./overlay.nix { tmdSrc = self; };
    };
}
