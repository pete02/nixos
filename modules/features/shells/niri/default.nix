{...}: {
  flake.nixosModules.shells-niri = {
    lib,
    config,
    pkgs,
    ...
  }: let
    cfg = config.shells.niri;
  in {
    options.shells.niri = {
      enable = lib.mkEnableOption "Niri desktop";
    };

    config = lib.mkIf cfg.enable {
      programs.niri.enable = true;
      environment.systemPackages = with pkgs; [
        niri
        xwayland-satellite
        rofi
      ];

      environment.etc."niri/config.kdl".source = ./config.kdl;
    };
  };
}
