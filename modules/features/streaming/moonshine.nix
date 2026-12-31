{...}: {
  flake.nixosModules.streaming-moonshine = {
    config,
    lib,
    inputs,
    ...
  }: let
    steamHome = "${config.users.users.${config.username}.home}/.local/share/Steam";
  in {
    imports = [inputs.moonshine.nixosModules.default];

    options = {
      streaming.moonshine = {
        enable = lib.mkEnableOption "enables moonshine";
      };
    };
    config = lib.mkIf config.streaming.moonshine.enable {
      gaming = {
        steam = true;
        rpcs3 = true;
        performance = true;
        graphics = true;
        compatibility = true;
      };
      hardware.uinput.enable = true;
      boot.kernelModules = ["uinput" "uhid"];
      services.udev.extraRules = ''
        KERNEL=="uinput", SUBSYSTEM=="misc", TAG+="uaccess", OPTIONS+="static_node=uinput", GROUP="uinput", MODE="0660"
        KERNEL=="uhid", SUBSYSTEM=="misc", OPTIONS+="static_node=uhid", GROUP="uinput", MODE="0660"

              
      '';

      users.users.${config.username}.extraGroups = lib.mkAfter [
        "input"
        "video"
        "render"
        "uinput"
        "moonshine"
      ];

      services.moonshine = {
        enable = true;
        user = config.username;

        settings = {
          application = [
            {
              title = "Steam";
              command = [
                "/run/current-system/sw/bin/sh"
                "-c"
                "exec env SDL_JOYSTICK_HIDAPI=0 /run/current-system/sw/bin/steam -steamos3 steam://open/bigpicture"
              ];
              steam_integration = true;
              stdout = "journal";
              stderr = "journal";
            }
          ];

          application_scanner = [
            {
              type = "steam";
              library = steamHome;
              command = [
                "/run/current-system/sw/bin/sh"
                "-c"
                "exec env SDL_JOYSTICK_HIDAPI=0 /run/current-system/sw/bin/steam -steamos3 -bigpicture steam://rungameid/{game_id}"
              ];
            }
          ];

          ui.allowed_networks = [
            "127.0.0.1/32"
            "::1/128"
            "192.168.88.0/24"
            "10.0.0.0/24"
          ];
        };

        openFirewall = true;
      };

      networking.firewall = {
        allowedTCPPorts = [47990];
        allowedUDPPorts = [47990];
      };
    };
  };
}
