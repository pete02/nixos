{...}: {
  flake.nixosModules.streaming-moonshine = {
    config,
    lib,
    inputs,
    pkgs,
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

      users.users.moonshine = {
        isNormalUser = true;
        uid = 1001; # pick a uid that's free on that host
        home = config.streaming.moonshine.home;
        createHome = true;
        extraGroups = ["input" "video" "render" "uinput"];
      };

      hardware.uinput.enable = true;
      boot.kernelModules = ["uinput" "uhid"];
      services.udev.extraRules = ''
        KERNEL=="uhid", SUBSYSTEM=="misc", GROUP="input", MODE="0660"
      '';

      services.moonshine = {
        enable = true;
        user = "moonshine";

        settings = {
          application = [
            {
              title = "Steam";
              command = [
                (pkgs.writeShellScript "moonshine-steam-debug" ''
                  echo "=== Environment ===" >&2
                  env | sort >&2

                  echo "=== Account ===" >&2
                  id >&2
                  getent passwd "$(id -un)" >&2

                  echo "=== Paths ===" >&2
                  printf 'HOME=%s\n' "$HOME" >&2
                  printf 'XDG_DATA_HOME=%s\n' "''${XDG_DATA_HOME-}" >&2
                  printf 'XDG_CONFIG_HOME=%s\n' "''${XDG_CONFIG_HOME-}" >&2

                  sleep 30
                '')
              ];

              steam_integration = true;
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
