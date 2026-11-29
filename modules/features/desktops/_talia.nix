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
  config = lib.mkIf (config.desktop.desktop == "talia") {
    shells = {
      common-tools = true;
      hyprland = {
        enable = true;
        autoLogin = false;
        headlessOutputs =
          lib.optionals config.shells.hyprland.headless
          (map (m: m.output) config.desktop.monitors);
        extraConfig = ''
          hl.on("hyprland.start", function()
            hl.exec_cmd("${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent")
          end)
          hl.config({
            misc = {
              force_default_wallpaper = 2,
            },
          })
          ${monitorConfig}

          ${lib.optionalString (builtins.length config.desktop.monitors > 1) ''
            local function move_window_relative(delta)
              return function()
                local ws = hl.get_active_workspace()
                if not ws then return end
                local max_workspaces = #hl.get_monitors()
                local target = math.max(1, math.min(ws.id + delta, max_workspaces))
                if target ~= ws.id then
                  hl.dispatch(hl.dsp.window.move({ workspace = target }))
                end
              end
            end

            hl.bind("SUPER + LEFT", move_window_relative(-1))
            hl.bind("SUPER + RIGHT", move_window_relative(1))
          ''}
          hl.bind("SUPER + C", hl.dsp.exec_cmd("hyprctl dispatch movecursor 1720 720"))
          hl.bind("SUPER + N", hl.dsp.exec_cmd("/home/pete/wallpapers/switch.sh"))
          hl.on("hyprland.start", function()
            hl.exec_cmd("hyprctl dispatch workspace 1")
          end)
        '';
        extraWayleConfig = ''
          [[bar.layout]]
          monitor = "*"
          right = [
            "volume",
            "netstat",
            "clock",
            "systray",
            "notifications",
            "network",
            "bluetooth",
            "battery",
          ]
        '';
      };
    };

    common-tools.books = true;
    common-tools.school = true;

    #fingerprint stuff
    services.fprintd.enable = true;
    security.polkit.enable = true;
    services.gnome.gnome-keyring.enable = true;
    security.pam.services.login.fprintAuth = false;

    environment.systemPackages = with pkgs; [
      via
      moonlight-qt
      pkgs.bitwarden-desktop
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
