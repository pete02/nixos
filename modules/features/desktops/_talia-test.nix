{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) concatMapStringsSep optionalString;
  kdlString = value: builtins.toJSON value;

  monitorConfig =
    concatMapStringsSep "\n"
    (entry: let
      monitor = entry.monitor;
      name = lib.removePrefix "desc:" monitor.output;
      # "1920x1080" or "1920x1080@60"; anything else lets niri choose
      hasMode = builtins.match "[0-9]+x[0-9]+(@[0-9.]+)?" monitor.mode != null;
      # "0x0" style; anything else (e.g. "auto") is placed automatically
      position = builtins.match "(-?[0-9]+)x(-?[0-9]+)" monitor.position;
    in ''
      output ${kdlString name} {
          ${optionalString hasMode "mode ${kdlString monitor.mode}"}
          ${optionalString (position != null)
        "position x=${builtins.elemAt position 0} y=${builtins.elemAt position 1}"}
          scale 1
      }
    '')
    (lib.imap0 (index: monitor: {inherit index monitor;}) config.desktop.monitors);
in {
  config = lib.mkIf (config.desktop.desktop == "talia-test") {
    shells = {
      common-tools = true;
      niri = {
        enable = true;
        extraNiriConfig = [monitorConfig];
      };
    };

    common-tools.books = true;
    common-tools.school = true;

    #fingerprint stuff
    services.fprintd.enable = true;
    security.polkit.enable = true;

    security.pam.services.login.fprintAuth = false;

    environment.systemPackages = with pkgs; [
      via
      moonlight-qt
      whatsapp-electron
      hyprpolkitagent
      gnome-network-displays
    ];
    networking.firewall = {
      allowedTCPPorts = [7236 7250];
      trustedInterfaces = ["p2p-wl+"];
    };

    dev = {
      enable = true;
      vscode = true;
      android = true;
      ld = true;
    };
  };
}
