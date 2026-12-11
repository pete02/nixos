{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.plasma-bigscreen;
  kde = pkgs.kdePackages;
  plasmaVersion = lib.versions.majorMinor kde.plasma-workspace.version;

  addPatch = patch: pkg:
    pkg.overrideAttrs (old: {
      patches = (old.patches or []) ++ [patch];
    });

  # Plasma 6.6: our pinned build, with the home-menu manual-latch fix.
  # Plasma 6.8+: nixpkgs' build, with the home-screen-while-apps-minimized fix.
  defaultPackage =
    if plasmaVersion == "6.6"
    then addPatch ./bigscreen-auto-capture.patch (kde.callPackage ./package.nix {})
    else addPatch ./bigscreen-home-controller-6.8.patch kde.plasma-bigscreen;
in {
  options.programs.plasma-bigscreen = {
    enable = lib.mkEnableOption "the Plasma Bigscreen session";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPackage;
      defaultText = lib.literalMD "patched `./package.nix` on Plasma 6.6, otherwise patched `kdePackages.plasma-bigscreen`";
      description = "The Plasma Bigscreen package to use.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          lib.versions.majorMinor cfg.package.version == plasmaVersion;
        message = "Plasma Bigscreen ${cfg.package.version} doesn't match this host's Plasma ${kde.plasma-workspace.version}.";
      }
    ];

    services.desktopManager.plasma6.enable = true;

    # Registers the session only; the display manager and login stay your choice
    services.displayManager.sessionPackages = [cfg.package];

    # Needed in the system profile so the session's QML imports resolve
    environment.systemPackages =
      [cfg.package]
      ++ (with kde; [
        kdeconnect-kde
        kirigami-addons
        milou
        plasma-nano
        plasma-nm
        plasma-pa
      ]);

    # Controller input; the session user must also be in the "input" group
    boot.kernelModules = ["uinput"];
    services.udev.packages = [cfg.package];
  };
}
