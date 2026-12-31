{inputs, ...}: {
  imports = [inputs.treefmt-nix.flakeModule];

  perSystem = {
    # keep-sorted start
    lib,
    pkgs,
    # keep-sorted end
    ...
  }: let
    inherit (lib) getExe;
  in {
    treefmt = {
      projectRootFile = "flake.nix";

      programs = {
        # keep-sorted start block=yes
        alejandra.enable = true;
        biome.enable = true;
        deadnix.enable = true;
        keep-sorted.enable = true;
        nixf-diagnose.enable = true;
        ruff-check.enable = true;
        ruff-format.enable = true;
        rumdl-format.enable = true;
        shellcheck = {
          enable = true;
          severity = "style";
        };
        shfmt.enable = true;
        statix.enable = true;
        stylua.enable = true;
        tombi.enable = true;
        yamlfmt = {
          enable = true;
          settings.formatter.include_document_start = true;
        };
        yamllint.enable = true;
        # keep-sorted end
      };

      settings = {
        formatter = {
          # keep-sorted start block=yes newline_separated=yes
          albedo-luau = {
            command = getExe pkgs.stylua;
            options = ["--config-path" "${../../albedo-monitor/.stylua.toml}"];
            includes = [
              # keep-sorted start
              "albedo-monitor/*.luau"
              "tests/albedo.luau"
              # keep-sorted end
            ];
          };

          forges-activity-test = {
            command = getExe pkgs.stylua;
            options = ["--config-path" "${../../forges/.stylua.toml}"];
            includes = [
              # keep-sorted start
              "tests/forges-activity.luau"
              # keep-sorted end
            ];
          };

          forges-luau = {
            command = getExe pkgs.stylua;
            options = ["--config-path" "${../../forges/.stylua.toml}"];
            includes = [
              # keep-sorted start
              "forges/*.luau"
              "forges/lib/*.luau"
              "tests/forges.luau"
              # keep-sorted end
            ];
          };

          hypr-displays-luau = {
            command = getExe pkgs.stylua;
            options = ["--config-path" "${../../hypr-displays/.stylua.toml}"];
            includes = [
              # keep-sorted start
              "hypr-displays/*.luau"
              "hypr-displays/lib/*.luau"
              "tests/hypr-displays.luau"
              # keep-sorted end
            ];
          };

          noctaproton-luau = {
            command = getExe pkgs.stylua;
            options = ["--config-path" "${../../noctaproton-vpn/.stylua.toml}"];
            includes = [
              # keep-sorted start
              "noctaproton-vpn/*.luau"
              "tests/noctaproton.luau"
              # keep-sorted end
            ];
          };

          surge-luau = {
            command = getExe pkgs.stylua;
            options = ["--config-path" "${../../surge/.stylua.toml}"];
            includes = [
              # keep-sorted start
              "surge/*.luau"
              "tests/surge.luau"
              # keep-sorted end
            ];
          };
          # keep-sorted end
        };

        global.excludes = [
          # keep-sorted start
          ".tack/*"
          # keep-sorted end
        ];
      };
    };
  };
}
