{self, ...}: {
  flake.nixosConfigurations.tress = self.lib.mkHost {
    hostname = "tress";
    system = "x86_64-linux";
    modules = [
      ./_hardware-configuration.nix
      ./_configuration.nix
    ];
  };
}
