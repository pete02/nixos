{...}:{
  flake.nixosModules.streaming-moonshine ={
    config,
    lib,
    inputs,
    ...
  }:{

    imports = [ inputs.moonshine.nixosModules.default];

    options={
      streaming.moonshine={
        enable= lib.mkEnableOption "enables moonshine";
        home=lib.mkOption {
          type=lib.types.str;
          description= "Where is the moonshine home set";
          default= "/srv/moonashine";
        };
      };
    };
    config=  lib.mkIf config.streaming.moonshine.enable {
      gaming = {
        steam = true;
        rpcs3 = true;
        performance = true;
        graphics = true;
        compatibility = true;
      };
      users.users.moonshine = {
        isNormalUser = true;
        uid = 1001;              # pinned, which also fixes the uid assertion
        home = config.streaming.moonshine.home;
        createHome = true;
        extraGroups = [ "input" "video" "render" ];
      };

      systemd.tmpfiles.rules = [
        "d ${config.streaming.moonshine.home} 0700 ${config.username} users -"
      ];
      services.moonshine = {
        enable = true;
        user = config.username; # must be declared in users.users
        # Required: the default application points at /usr/bin/steam, which doesn't exist on NixOS.
        environment = {
          HOME = config.streaming.moonshine.home;
        };
        settings.application = [
          {
            title = "Steam";
            command = [ "/run/current-system/sw/bin/steam" "-steamos3" "steam://open/bigpicture" ];
            steam_integration = true;
          }
        ];
        # Opens the ports on these interfaces only; see Security below.
        #firewallInterfaces = [ "enp12s0" ];
      };
    };
  };
}