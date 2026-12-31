{inputs, ...}: {
  imports = [inputs.treefmt-nix.flakeModule];

  perSystem = {pkgs, ...}: {
    treefmt = {
      settings.global.excludes = [".tack/*"];

      programs = {
        # keep-sorted start
        alejandra.enable = true;
        deadnix.enable = true;
        nixf-diagnose.enable = true;
        statix.enable = true;
        # keep-sorted end

        # keep-sorted start block=yes
        yamlfmt = {
          enable = true;
          settings.formatter.include_document_start = true;
        };
        yamllint.enable = true;
        # keep-sorted end

        # keep-sorted start block=yes
        biome.enable = true;
        keep-sorted.enable = true;
        ruff-check.enable = true;
        ruff-format.enable = true;
        rumdl-format.enable = true;
        shellcheck = {
          enable = true;
          severity = "style";
        };
        shfmt.enable = true;
        stylua.enable = true;
        tombi.enable = true;
        # keep-sorted end
      };

      settings.formatter.albedo-luau = {
        command = "${pkgs.stylua}/bin/stylua";
        options = ["--config-path" "${../../albedo-monitor/.stylua.toml}"];
        includes = [
          # keep-sorted start
          "albedo-monitor/*.luau"
          "tests/albedo.luau"
          # keep-sorted end
        ];
      };

      settings.formatter.forges-activity-test = {
        command = "${pkgs.stylua}/bin/stylua";
        options = ["--config-path" "${../../forges/.stylua.toml}"];
        includes = ["tests/forges-activity.luau"];
      };

      settings.formatter.forges-luau = {
        command = "${pkgs.stylua}/bin/stylua";
        options = ["--config-path" "${../../forges/.stylua.toml}"];
        includes = [
          # keep-sorted start
          "forges/*.luau"
          "forges/lib/*.luau"
          "tests/forges.luau"
          # keep-sorted end
        ];
      };

      settings.formatter.hypr-displays-luau = {
        command = "${pkgs.stylua}/bin/stylua";
        options = ["--config-path" "${../../hypr-displays/.stylua.toml}"];
        includes = [
          # keep-sorted start
          "hypr-displays/*.luau"
          "hypr-displays/lib/*.luau"
          "tests/hypr-displays.luau"
          # keep-sorted end
        ];
      };

      settings.formatter.noctaproton-luau = {
        command = "${pkgs.stylua}/bin/stylua";
        options = ["--config-path" "${../../noctaproton-vpn/.stylua.toml}"];
        includes = [
          # keep-sorted start
          "noctaproton-vpn/*.luau"
          "tests/noctaproton.luau"
          # keep-sorted end
        ];
      };

      settings.formatter.surge-luau = {
        command = "${pkgs.stylua}/bin/stylua";
        options = ["--config-path" "${../../surge/.stylua.toml}"];
        includes = ["surge/*.luau" "tests/surge.luau"];
      };

      projectRootFile = "flake.nix";
    };
  };
}
