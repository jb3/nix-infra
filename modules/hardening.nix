{ ... }:
{
  services.fail2ban = {
    enable = true;
    maxretry = 5;
    bantime = "1h";
    bantime-increment = {
      enable = true;
      maxtime = "168h";
    };
  };

  services.openssh.settings = {
    AllowUsers = [ "joe" ];
    MaxAuthTries = 3;
    LoginGraceTime = 20;
    X11Forwarding = false;
    AllowAgentForwarding = false;
  };

  security.sudo.execWheelOnly = true;
  nix.settings.allowed-users = [ "@wheel" ];

  services.nginx.serverTokens = false;

  boot.tmp.cleanOnBoot = true;
}
