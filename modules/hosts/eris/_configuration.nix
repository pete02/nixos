{pkgs, ...}: {
  system.stateVersion = "26.05";
  username = "pete";
  hostname = "eris";
  nixbuilder = {
    cache.client = {
      enable = true;
      cachePush = false;
    };
    usesBuilders = true;
  };

  nix.settings.max-jobs = 0;
  connectivity = {
    wireguard.pihlajatie = {
      endpoint = "lumilukko.com:13231";
      allowed_ips = ["10.0.0.1/32" "192.168.88.0/24"];
    };
  };

  healthcheck = {
    enable = true;
    devices = ["/dev/sda"];
    memSize = "128M";
    schedule = "Sun 12:00";
  };

  networking.hosts."192.168.88.241" = [
    "git.lumilukko.com"
    "ntfy.lumilukko.com"
    "aria.local"
  ];

  networking.hosts."192.168.88.239" = [
    "raysha.local"
  ];

  samba.servers.rpi = {
    enable = true;
    credentialsSecret = "samba/rpi";

    shares.rpi = {
      path = "/data/rpi";
    };
  };

  systemd.tmpfiles.rules = [ "d /data/srv/longhorn-backup 0700 root root -" ];

  services.nfs.server = {
    enable = true;
    exports = ''
      /data/srv/longhorn-backup 192.168.88.241(rw,sync,no_subtree_check,no_root_squash) 192.168.88.245(rw,sync,no_subtree_check,no_root_squash)
    '';
  };

  networking.firewall.allowedTCPPorts = [ 2049 ];

  nixos-management.gitops = {
    enable = true;
    keepGenerations = 2;
  };
  ssh.client.enable = true;
  environment.systemPackages = with pkgs; [
    kitty.terminfo
  ];
}
