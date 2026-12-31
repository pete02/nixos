{...}: {
  flake.nixosModules.shells-niri = {
    lib,
    config,
    pkgs,
    inputs,
    ...
  }: let
    cfg = config.shells.niri;
    toml = pkgs.formats.toml {};

    # Each snippet is its own included file, so several can have a binds {} block
    niriConfig = pkgs.writeText "config.kdl" (lib.concatMapStrings (file: ''
        include "${file}"
      '')
      ([./config.kdl] ++ map (pkgs.writeText "extra.kdl") cfg.extraNiriConfig));

    autolockToml = pkgs.writeText "autolock.toml" (lib.optionalString cfg.autoLock ''
      [hooks]
      started = "noctalia msg session lock"
    '');

    extraToml = toml.generate "noctalia-extra.toml" cfg.extraNoctaliaSettings;
  in {
    options.shells.niri = {
      enable = lib.mkEnableOption "Niri desktop";

      autoLock = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Lock the screen when Noctalia starts.";
      };

      extraNiriConfig = lib.mkOption {
        type = lib.types.listOf lib.types.lines;
        default = [];
        description = "KDL snippets applied after the base niri config.";
      };

      extraNoctaliaSettings = lib.mkOption {
        type = toml.type;
        default = {};
        description = "Noctalia settings applied over the base TOML.";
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

      security.pam.services.login.fprintAuth = false;

      xdg.portal = {
        extraPortals = [
          pkgs.xdg-desktop-portal-gtk
          pkgs.kdePackages.xdg-desktop-portal-kde
          pkgs.xdg-desktop-portal-gnome
        ];
        config.niri = {
          default = ["gnome" "gtk"];
          "org.freedesktop.impl.portal.ScreenCast" = ["gnome"];
          "org.freedesktop.impl.portal.FileChooser" = ["kde"];
          "org.freedesktop.impl.portal.Access" = ["gtk"];
          "org.freedesktop.impl.portal.Notification" = ["gtk"];
          "org.freedesktop.impl.portal.Secret" = ["gnome-keyring"];
        };
      };

      environment.etc."niri/config.kdl".source = niriConfig;

      systemd.tmpfiles.rules = let
        user = config.username;
        home = config.users.users.${user}.home;
      in [
        "d ${home}/.config/noctalia 0755 ${user} users -"
        "L+ ${home}/.config/noctalia/config.toml - - - - ${./noctalia.toml}"
        "L+ ${home}/.config/noctalia/autolock.toml - - - - ${autolockToml}"
        # Named zz- so it's merged last
        "L+ ${home}/.config/noctalia/zz-extra.toml - - - - ${extraToml}"
      ];
    };
  };
}
