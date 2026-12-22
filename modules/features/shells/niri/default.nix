{...}: {
  flake.nixosModules.shells-niri = {
    lib,
    config,
    pkgs,
    inputs,
    ...
  }: let
    cfg = config.shells.niri;
  in {
    options.shells.niri = {
      enable = lib.mkEnableOption "Niri desktop";
      autoLogin = lib.mkEnableOption "automatic login into Niri";
    };

    config = lib.mkIf cfg.enable {
      programs.niri.enable = true;
      environment.systemPackages = with pkgs; [
        niri
        xwayland-satellite
        rofi
        inputs.noctalia.packages.${system}.default
      ];

      displayManager = {
        enable = true;
        backend = "greetd";
        autoLogin = cfg.autoLogin;
        sessionCommand = "${config.programs.niri.package}/bin/niri-session";
      };

      xdg.portal = {
        extraPortals = [pkgs.xdg-desktop-portal-gtk];
        config.niri = {
          default = ["gnome" "gtk"];
          "org.freedesktop.impl.portal.FileChooser" = ["kde"];
          "org.freedesktop.impl.portal.Access" = ["gtk"];
          "org.freedesktop.impl.portal.Notification" = ["gtk"];
          "org.freedesktop.impl.portal.Secret" = ["gnome-keyring"];
        };
      };

      environment.etc."niri/config.kdl".source = ./config.kdl;

      systemd.tmpfiles.rules = let
        user = config.username;
        home = config.users.users.${user}.home;
      in [
        "d ${home}/.config/noctalia 0755 ${user} users -"
        "L+ ${home}/.config/noctalia/config.toml - - - - ${./noctalia.toml}"
      ];
    };
  };
}
