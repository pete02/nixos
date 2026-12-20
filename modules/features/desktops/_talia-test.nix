{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) concatMapStringsSep optionalString;
  luaString = value:
    builtins.toJSON value;

  monitorConfig =
    concatMapStringsSep "\n"
    (entry: ''
      hl.monitor({
        output = ${luaString entry.monitor.output},
        mode = ${luaString entry.monitor.mode},
        position = ${luaString entry.monitor.position},
        scale = 1,
        ${optionalString (entry.monitor.bitdepth != null) ''
        bitdepth = ${toString entry.monitor.bitdepth},
      ''}
      })

      hl.workspace_rule({
        workspace = "${toString (entry.index + 1)}",
        monitor = ${luaString entry.monitor.output},
        default = true,
      })
    '')
    (lib.imap0 (index: monitor: {inherit index monitor;}) config.desktop.monitors);
in {
  config = lib.mkIf (config.desktop.desktop == "talia-test") {
    shells = {
      common-tools = true;
      niri.enable = true;
    };

    common-tools.books = true;
    common-tools.school = true;

    #fingerprint stuff
    services.fprintd.enable = true;
    security.polkit.enable = true;

    security.pam.services.login.fprintAuth = true;
    programs.nm-applet.enable = true;

    environment.systemPackages = with pkgs; [
      via
      moonlight-qt
      whatsapp-electron
      hyprpolkitagent
    ];

    dev = {
      enable = true;
      vscode = true;
      android = true;
      ld = true;
    };
  };
}
