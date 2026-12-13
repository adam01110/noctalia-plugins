{inputs, ...}: {
  imports = [inputs.treefmt-nix.flakeModule];

  perSystem = {pkgs, ...}: {
    treefmt = {
      # Tack owns its generated resolver and lock file.
      settings.global.excludes = [".tack/default.nix" ".tack/pins.lock.json"];

      programs = {
        # keep-sorted start
        alejandra.enable = true;
        deadnix.enable = true;
        nixf-diagnose.enable = true;
        statix.enable = true;
        # keep-sorted end

        # keep-sorted start
        yamlfmt.enable = true;
        yamllint.enable = true;
        # keep-sorted end

        # keep-sorted start
        biome.enable = true;
        keep-sorted.enable = true;
        rumdl-format.enable = true;
        stylua.enable = true;
        taplo.enable = true;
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
