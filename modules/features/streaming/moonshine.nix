{...}: {
  flake.nixosModules.streaming-moonshine = {
    config,
    lib,
    inputs,
    ...
  }: {
    imports = [inputs.moonshine.nixosModules.default];

    options = {
      streaming.moonshine = {
        enable = lib.mkEnableOption "enables moonshine";
        home = lib.mkOption {
          type = lib.types.str;
          description = "Where is the moonshine home set";
          default = "/srv/moonashine";
        };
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
        KERNEL=="uhid", SUBSYSTEM=="misc", GROUP="input", MODE="0660"
      '';

      users.users.pete.extraGroups = lib.mkAfter [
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
                "sleep 5; exec /run/current-system/sw/bin/steam -steamos3 steam://open/bigpicture"
              ];
              steam_integration = false;
              stdout = "journal";
              stderr = "journal";
            }
          ];

          ui.allowed_networks = [
            "127.0.0.1/32"
            "::1/128"
            "192.168.88.0/24"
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
