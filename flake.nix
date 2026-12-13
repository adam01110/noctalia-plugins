{
  description = "Customized Noctalia plugins";

  outputs = {self, ...}: let
    inputs =
      (import ./.tack) {}
      // {
        self = self';
      };
    self' = self // {inherit inputs;};
  in
    inputs.flake-parts.lib.mkFlake {inherit inputs;} {
      systems = inputs.nixpkgs.lib.systems.flakeExposed;
      imports = with inputs; [(import-tree ./nix/modules)];
    };
}
