
{ ... }:

{

  username = "pete";
  hostname = "tress";
  connectivity = {
    bluetooth = true;
    wifi={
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

}
