# Shared knobs for the installer targets (not your fleet hosts).
{
  username = "pete";
  initialPassword = "Oma2026#rpi"; # change me
  sshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIUhsGsyfzomiVKseLnwXfcMHDZZl/uwo/FcFSDJPohE talia"
  ];
  timeZone = "UTC";
  locale = "en_US.UTF-8";
  stateVersion = "26.11";
}
