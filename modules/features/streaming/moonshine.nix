{...}:{
  flake.nixosModules.streaming-moonshine ={
    config,
    lib,
    ...
  }:{
    options={
      streaming.moonshine.enable= lib.mkEnableOption "enables moonshine";
    };
    config={
      gaming = {
        steam = true;
        rpcs3 = true;
        performance = true;
        graphics = true;
        compatibility = true;
      };

      services.moonshine = {
        enable = true;
        user = config.username; # must be declared in users.users
        # Required: the default application points at /usr/bin/steam, which doesn't exist on NixOS.
        settings.application = [
          {
            title = "Steam";
            command = [ "/run/current-system/sw/bin/steam" "-steamos3" "steam://open/bigpicture" ];
            steam_integration = true;
          }
        ];
        # Opens the ports on these interfaces only; see Security below.
        firewallInterfaces = [ "enp12s0" ];
      };
    };
  };
}