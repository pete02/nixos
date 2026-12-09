{...}: {
  flake.nixosModules.connectivity-wifi = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cfg = config.connectivity.wifi;
  in {
    options = {
      connectivity.wifi = {
        enable = lib.mkEnableOption "wireless via NetworkManager";
        backend = lib.mkOption {
          type = lib.types.enum ["iwd" "wpa_supplicant"];
          default = "iwd";
          description = "Wi-Fi backend for NetworkManager";
        };
        Ssid = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "SSID to autoconnect to on boot";
        };
        force6ghz = lib.mkEnableOption "pinning the connection to the 6 GHz BSSID (WPA3/SAE)";
        bssid6ghz = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "8E:78:48:EE:3F:A3";
          description = "BSSID of the router's 6 GHz radio, used when force6ghz is enabled";
        };
      };
    };

    config = lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = !cfg.force6ghz || cfg.bssid6ghz != null;
          message = "connectivity.wifi.force6ghz requires connectivity.wifi.bssid6ghz to be set";
        }
      ];

      environment.systemPackages = [pkgs.iw];

      networking.networkmanager = {
        enable = lib.mkForce true;
        wifi.backend = cfg.backend;
        wifi.powersave = false;
      };

      networking.wireless.iwd = {
        enable = true;
        settings = {
          General.Country = "FI";
          Rank.BandModifier6GHz = 3.0;
          Settings = {
            AutoConnect = true;
          };
        };
      };

      systemd.services.NetworkManager-wait-online.enable = false;
      users.users.${config.username or "root"}.extraGroups = ["networkmanager"];

      sops.secrets."wifi/psk" = {};
      sops.templates."wifi-env".content = ''
        WIFI_PSK=${config.sops.placeholder."wifi/psk"}
      '';

      hardware.wirelessRegulatoryDatabase = true;
      boot.extraModprobeConfig = ''
        options cfg80211 ieee80211_regdom="FI"
      '';

      networking.networkmanager.ensureProfiles = {
        environmentFiles = [config.sops.templates."wifi-env".path];
        profiles = lib.mkIf (cfg.Ssid != null) {
          home-wifi = {
            connection = {
              id = "home-wifi";
              type = "wifi";
              autoconnect = true;
            };
            wifi =
              {
                mode = "infrastructure";
                ssid = cfg.Ssid;
              }
              // lib.optionalAttrs cfg.force6ghz {
                bssid = cfg.bssid6ghz;
              };
            wifi-security =
              if cfg.force6ghz
              then {
                key-mgmt = "sae";
                pmf = "required";
                psk = "$WIFI_PSK";
              }
              else {
                key-mgmt = "wpa-psk";
                psk = "$WIFI_PSK";
              };
            ipv4.method = "auto";
            ipv6.method = "auto";
          };
        };
      };
    };
  };
}
