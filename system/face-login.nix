# Face login that also opens the keyring. Run "sudo face-login-setup" once, and again after changing the password.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  file = "/var/lib/face-login/password";

  setup = pkgs.writeShellApplication {
    name = "face-login-setup";
    runtimeInputs = [ config.systemd.package ];
    text = ''
      [ "$(id -u)" = 0 ] || { echo "Run this with sudo."; exit 1; }
      read -rsp "Your login password: " password; echo
      read -rsp "Once more: " again; echo
      [ -n "$password" ] && [ "$password" = "$again" ] || { echo "They are not the same, nothing was saved."; exit 1; }
      umask 077
      mkdir -p "$(dirname ${file})"
      printf %s "$password" | systemd-creds encrypt --with-key=tpm2 --tpm2-pcrs= --name=face-login - ${file}
      echo "Saved, encrypted with the TPM."
    '';
  };

  # Only root's login process can read the key, and it expires after 10 seconds
  loadPassword = pkgs.writeShellScript "face-login-load" ''
    set -o pipefail
    key=$(${config.systemd.package}/bin/systemd-creds decrypt --name=face-login --newline=no ${file} - \
      | ${pkgs.keyutils}/bin/keyctl padd user face-login @s) || exit 1
    ${pkgs.keyutils}/bin/keyctl timeout "$key" 10
  '';

  security = "${config.security.pam.package}/lib/security";
in
{
  environment.systemPackages = [ setup ];

  security.pam.services.gdm-password.rules.auth =
    lib.mapAttrs (_: rule: rule // { order = rule.order + 9000; })
      {
        face = {
          order = 0;
          control = "[success=ignore default=4]"; # not recognised: skip to the password
          modulePath = "${config.services.howdy.package}/lib/security/pam_howdy.so";
        };
        face-load = {
          order = 10;
          control = "optional";
          modulePath = "${security}/pam_exec.so";
          args = [
            "quiet"
            "${loadPassword}"
          ];
        };
        face-password = {
          order = 20;
          control = "optional";
          modulePath = "${config.systemd.package}/lib/security/pam_systemd_loadkey.so";
          settings.keyname = "face-login";
        };
        face-keyring = {
          order = 30;
          control = "optional";
          modulePath = "${pkgs.gnome-keyring}/lib/security/pam_gnome_keyring.so";
        };
        face-done = {
          order = 40;
          control = "sufficient";
          modulePath = "${security}/pam_permit.so";
        };
      };
}
