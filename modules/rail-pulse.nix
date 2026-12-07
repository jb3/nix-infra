{ config, ... }:
let
  domain = "railpulse.jb3.dev";
in
{
  age.secrets.rail-pulse-env.file = ../secrets/rail-pulse-env.age;

  services.rail-pulse = {
    enable = true;
    host = domain;
    environmentFile = config.age.secrets.rail-pulse-env.path;
  };

  # A new secret must restart the service, because the file path does not change.
  systemd.services.rail-pulse.restartTriggers = [ config.age.secrets.rail-pulse-env.file ];

  services.nginx.virtualHosts.${domain} = {
    useACMEHost = "jb3.dev-prod";
    forceSSL = true;
    http2 = false;

    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString config.services.rail-pulse.port}";
      proxyWebsockets = true;
      recommendedProxySettings = true;
    };
  };
}
