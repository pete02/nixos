{...}: {
  flake.nixosModules.shells-niri = {
    lib,
    config,
    pkgs,
    inputs,
    ...
  }: let
    cfg = config.shells.niri;

    # Empty when autoLock is off, so toggling it also removes the hook
    autolockToml = pkgs.writeText "autolock.toml" (lib.optionalString cfg.autoLock ''
      [hooks]
      started = "noctalia msg session lock"
    '');
  in {
    options.shells.niri = {
      enable = lib.mkEnableOption "Niri desktop";
      autoLock = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Lock the screen when Noctalia starts.";
      };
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
        autoLogin = true;
        sessionCommand = "${config.programs.niri.package}/bin/niri-session";
      };

      xdg.portal = {
        extraPortals = [
          pkgs.xdg-desktop-portal-gtk
          pkgs.kdePackages.xdg-desktop-portal-kde
        ];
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
        "L+ ${home}/.config/noctalia/autolock.toml - - - - ${autolockToml}"
      ];
    };
  };
}
