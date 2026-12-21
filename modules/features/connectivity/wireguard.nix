{self, ...}: {
  flake.nixosModules.connectivity-wireguard = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cfg = config.connectivity.wireguard;
    sites = builtins.attrNames cfg;
    firstSite = builtins.head sites;
    secretName = site: kind: "wireguard/${site}/${kind}";
    autoconnect = lib.any (site: site.autoconnect) (lib.attrValues cfg);
    dnsServers = lib.unique (lib.concatMap (site: site.dns) (lib.attrValues cfg));

    # Desktop hosts run NetworkManager; everything else uses systemd-networkd.
    useNM = config.networking.networkmanager.enable;

    # Env var names used to inject sops secrets into the NM profile.
    envVar = site: kind: "WG_${lib.toUpper (lib.replaceStrings ["-" "."] ["_" "_"] site)}_${lib.toUpper kind}";
    ref = site: kind: "$" + envVar site kind;
    withPort = ep:
      if lib.hasInfix ":" ep
      then ep
      else "${ep}:51820";
  in {
    options.connectivity.wireguard = lib.mkOption {
      description = "WireGuard site configurations.";
      default = {};
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          endpoint = lib.mkOption {
            type = lib.types.str;
            default = "lumilukko.com";
            description = "WireGuard peer endpoint.";
          };
          allowed_ips = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            description = "Allowed IP ranges for the peer.";
          };
          address = lib.mkOption {
            type = lib.types.str;
            default = self.lib.fleet.wireguard.hosts.${config.hostname} or (throw "connectivity.wireguard: no address for ${config.hostname} in fleet.wireguard.hosts; set `address` explicitly");
            description = "Local WireGuard interface address.";
          };
          dns = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = ["192.168.88.1"];
            description = "DNS servers to use through the tunnel.";
          };
          autoconnect = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
              Whether wg0 is brought up automatically at boot. The interface is
              shared by all sites, so it autoconnects if any site enables this.
              With networkd, bring it up manually via `networkctl up wg0`; with
              NetworkManager, toggle it from the applet or `nmcli connection up wg0`.
            '';
          };
        };
      });
    };

    config = lib.mkIf (cfg != {}) (lib.mkMerge [
      # Shared between both backends.
      {
        sops.secrets =
          lib.foldl' (acc: site:
            acc
            // {
              ${secretName site "private_key"} =
                {key = "services/wireguard/${site}/private_key";}
                // lib.optionalAttrs (!useNM) {
                  owner = "systemd-network";
                  group = "systemd-network";
                  mode = "0400";
                };
              ${secretName site "public_key"} =
                {key = "services/wireguard/${site}/public_key";}
                // lib.optionalAttrs (!useNM) {
                  owner = "systemd-network";
                  group = "systemd-network";
                  mode = "0440";
                };
            }) {}
          sites;

        networking.firewall.allowedUDPPorts = [51820];
        environment.systemPackages = [pkgs.wireguard-tools];
      }

      # Servers: systemd-networkd.
      (lib.mkIf (!useNM) {
        networking.networkmanager.unmanaged = ["wg0"];
        networking.useNetworkd = true;

        systemd.network = {
          enable = true;

          networks."50-wg0" = {
            matchConfig.Name = "wg0";
            address = lib.mapAttrsToList (_: site: site.address) cfg;
            dns = dnsServers;
            # Route all DNS lookups through this link.
            domains = lib.optional (dnsServers != []) "~.home";
            linkConfig = lib.mkIf (!autoconnect) {
              ActivationPolicy = "manual";
              RequiredForOnline = "no";
            };
          };

          netdevs."50-wg0" = {
            netdevConfig = {
              Kind = "wireguard";
              Name = "wg0";
            };

            wireguardConfig = {
              ListenPort = 51820;
              PrivateKeyFile = config.sops.secrets.${secretName firstSite "private_key"}.path;
              RouteTable = "main";
              FirewallMark = 42;
            };

            wireguardPeers =
              lib.mapAttrsToList (site: settings: {
                PublicKeyFile = config.sops.secrets.${secretName site "public_key"}.path;
                AllowedIPs = settings.allowed_ips;
                Endpoint = settings.endpoint;
                PersistentKeepalive = 25;
              })
              cfg;
          };
        };
      })

      # Desktops: NetworkManager profile with secrets substituted at activation.
      (lib.mkIf useNM {
        sops.templates."wireguard-nm.env".content = lib.concatStringsSep "\n" (
          ["${envVar firstSite "private_key"}=${config.sops.placeholder.${secretName firstSite "private_key"}}"]
          ++ map (site: "${envVar site "public_key"}=${config.sops.placeholder.${secretName site "public_key"}}") sites
        );

        networking.networkmanager.ensureProfiles = {
          environmentFiles = [config.sops.templates."wireguard-nm.env".path];

          profiles.wg0 =
            {
              connection = {
                id = "wg0";
                type = "wireguard";
                interface-name = "wg0";
                autoconnect = lib.boolToString autoconnect;
              };

              wireguard = {
                private-key = ref firstSite "private_key";
                listen-port = "51820";
                fwmark = "42";
              };

              ipv4 =
                {method = "manual";}
                // lib.optionalAttrs (dnsServers != []) {
                  dns = lib.concatStringsSep ";" dnsServers + ";";
                  dns-search = "~.home;";
                }
                // lib.listToAttrs (lib.imap1
                  (i: site: lib.nameValuePair "address${toString i}" site.address)
                  (lib.attrValues cfg));

              ipv6.method = "ignore";
            }
            // lib.listToAttrs (lib.mapAttrsToList (site: settings:
                lib.nameValuePair ("wireguard-peer." + ref site "public_key") {
                  endpoint = withPort settings.endpoint;
                  allowed-ips = lib.concatStringsSep ";" settings.allowed_ips + ";";
                  persistent-keepalive = "25";
                })
              cfg);
        };
      })
    ]);
  };
}
