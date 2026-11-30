{...}: {
  username = "pete";
  hostname = "tress";
  connectivity = {
    bluetooth = true;
    wifi = {
      enable = true;
      Ssid = "Pete";
    };
    mDNS = true;
  };
  ssh.client.enable = true;
  samba.clients.server.enable = true;
  samba.clients.timelock.enable = true;
  dev = {
    enable = true;
    vscode = true;
    ld = true;
  };

  desktop.desktop = "tress";
  desktop.monitors = [
    {
      output = "desc:Dell Inc. AW3425DW DD5H274";
      mode = "3440x1440@167";
      position = "0x0";
      bitdepth = 10;
    }
    {
      output = "desc:AOC Q32G1WG4 0x00000669";
      mode = "2560x1440@100";
      position = "3440x0";
      bitdepth = 8;
    }
    {
      output = "desc:Valve Corporation ANX7530 U 0x00000001";
      mode = "800x1280@60";
      position = "6880x0";
      bitdepth = 8;
    }
  ];
}
