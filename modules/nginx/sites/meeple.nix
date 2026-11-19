{ ... }:
{
    systemd.tmpfiles.rules = [
        "d /var/www/meeple 0755 root root -"
    ];

    services.nginx.virtualHosts."meeple.jb3.dev" = {
        root = "/var/www/meeple";
        serverName = "meeple.jb3.dev";
        useACMEHost = "jb3.dev-prod";
        forceSSL = true;
        http2 = false;

        locations."/" = {
            index = "index.html";
            tryFiles = "$uri $uri/ =404";
        };
    };
}
