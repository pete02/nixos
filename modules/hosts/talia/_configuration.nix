{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    via
  ];

  hardware.keyboard.qmk.enable = true;
  services.udev.packages = with pkgs; [
    via
  ];

  username = "pete";
  hostname = "talia";
  connectivity = {
    bluetooth = true;
    wifi = {
      enable = true;
      backend = "wpa_supplicant";
    };
    mDNS = true;
    wireguard.lappari = {
      endpoint = "lumilukko.com:13231";
      address = "10.0.0.6";
      allowed_ips = ["10.0.0.0/24" "192.168.88.0/24"];
      autoconnect = false;
    };
  };
  ssh.client.enable = true;

  dev = {
    enable = true;
    vscode = true;
    ld = true;
  };

  nixbuilder.cache.client.enable = true;

  nixos-management.gitops.enable = true;
  common-tools.books = true;

  samba.clients.server.enable = true;
  k3s.client.enable = true;
  samba.clients.timelock.enable = true;

  gaming = {
    steam = true;
    compatibility = true;
  };

  desktop.desktop = "talia-test";
  desktop.monitors = [
    {
      output = "eDP-1";
      mode = "1920x1080";
      bitdepth = 10;
    }
    {
      output = "desc:Dell Inc. AW3425DW DD5H274";
      mode = "3440x1440@175";
      position = "1920x0";
      bitdepth = 10;
    }
  ];
}
