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
        extraGroups = [ "input" "video" "render" "uinput" ];
      };

      hardware.uinput.enable = true;
      boot.kernelModules = [ "uinput" "uhid" ];
      services.udev.extraRules = ''
        KERNEL=="uhid", SUBSYSTEM=="misc", GROUP="input", MODE="0660"
      '';

      services.moonshine = {
        enable = true;
        user = "moonshine";
        settings.application = [
          {
            title = "Steam";
            command = [ "/run/current-system/sw/bin/steam" "-steamos3" "steam://open/bigpicture" ];
            steam_integration = true;
          }
        ];
        # openFirewall = true;  # the upstream module has this; check its docs for the interface-restricted variant
      };
    };
  };
}