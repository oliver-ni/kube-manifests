# OIDC provider at id.berkeley.mt.
#
# Dex has no users of its own: Discord is the only login, and the ID token's
# `groups` claim carries the member's permissions, which the helper maps from
# their roles in the BMT server (permissions.toml in berkeleymt/id.berkeley.mt).

{ ... }:

let
  host = "id.berkeley.mt";
  port = 5556;

  config = builtins.toJSON {
    issuer = "https://${host}";

    # The cluster is IPv6-only.
    web.http = "[::]:${toString port}";

    storage = {
      type = "sqlite3";
      config.file = "/var/dex/dex.db";
    };

    oauth2.skipApprovalScreen = true;

    connectors = [{
      # Not `oauth`: only this connector refreshes. When an app redeems its
      # refresh token, Dex refreshes the Discord login and asks the helper
      # again, so the new ID token carries the member's current permissions.
      type = "oidc";
      id = "discord";
      name = "Discord";

      config = {
        issuer = "https://discord.com";
        # Same Discord app as webview and guts-scoreboard.
        clientID = "1108551511233011764";
        # Dex fills this in from its environment at startup.
        clientSecret = "$DISCORD_CLIENT_SECRET";
        redirectURI = "https://${host}/callback";
        # Dex adds `openid`.
        scopes = [ "identify" "email" "guilds.members.read" ];

        # The discord-userinfo sidecar (berkeleymt/id.berkeley.mt), which adds
        # the permissions Discord's own userinfo call knows nothing about.
        getUserInfo = true;
        providerDiscoveryOverrides.userInfoURL = "http://[::1]:8081/";
        userNameKey = "user_name";
        # Off by default because an upstream could claim any group; ours come
        # from the sidecar.
        insecureEnableGroups = true;
      };
    }];

    # One entry per app, with its secret as a key in the `dex-clients` Secret:
    #   { id = "volunteers"; name = "Volunteers"; secretEnv = "VOLUNTEERS_CLIENT_SECRET";
    #     redirectURIs = [ "https://volunteers.berkeley.mt/auth/callback" ]; }
    staticClients = [
      {
        id = "lemon";
        name = "Lemon";
        secretEnv = "LEMON_CLIENT_SECRET";
        redirectURIs = [
          "https://lemon.berkeley.mt/api/auth/callback"
          "https://localhost:8443/api/auth/callback"
        ];
      }
      {
        id = "live";
        name = "Live";
        secretEnv = "LIVE_CLIENT_SECRET";
        redirectURIs = [
          "https://live.berkeley.mt/admin/api/callback"
          "http://localhost:3003/admin/api/callback"
        ];
      }
      {
        id = "volunteers";
        name = "Volunteers";
        secretEnv = "VOLUNTEERS_CLIENT_SECRET";
        redirectURIs = [
          "https://volunteers.berkeley.mt/api/auth/discord/callback"
          "http://localhost:3000/api/auth/discord/callback"
        ];
      }
      {
        id = "webview";
        name = "Webview";
        secretEnv = "WEBVIEW_CLIENT_SECRET";
        redirectURIs = [ "https://pw.berkeley.mt/api/auth/oidc/callback" ];
      }
    ];
  };
in
{
  namespaces.bmt-auth.resources = {
    "apps/v1".Deployment.dex.spec = {
      replicas = 1;
      strategy.type = "Recreate";
      selector.matchLabels.app = "dex";

      template = {
        metadata.labels.app = "dex";
        # A subPath mount, so the pod only sees changes on restart.
        metadata.annotations."checksum/config" = builtins.hashString "sha256" config;
        # The helper's image is `latest`, which is only pulled when the pod starts.
        # Change this date to restart the pod after a new image is published.
        metadata.annotations."restarted-at" = "2026-12-07";

        spec = {
          containers.dex = {
            # master as of 2026-12-01. v2.46.1 hangs on the second refresh of a
            # login (dexidp/dex#5017); go back to a tag once v2.46.2 is out.
            image = "ghcr.io/dexidp/dex@sha256:ac1aaa0d8326f2e24aa9583beb3c0cb9ea6d45ca8ff70bbdb5a00d12704fe2b6";
            command = [ "dex" "serve" "/etc/dex/config.yaml" ];
            ports = [{ containerPort = port; }];
            envFrom = [
              { secretRef.name = "dex"; }
              { secretRef.name = "dex-clients"; }
            ];

            volumeMounts = [
              {
                name = "dex-data";
                mountPath = "/var/dex";
              }
              {
                name = "dex-config";
                mountPath = "/etc/dex/config.yaml";
                subPath = "config.yaml";
                readOnly = true;
              }
            ];

            readinessProbe.httpGet = { path = "/healthz"; inherit port; };
          };

          containers.discord-userinfo = {
            image = "ghcr.io/berkeleymt/id.berkeley.mt:latest";
            imagePullPolicy = "Always";
            # The BMT server, whose roles grant the permissions.
            env.DISCORD_GUILD_ID.value = "786701065856221205";
          };

          imagePullSecrets = [{ name = "ghcr-auth"; }];

          volumes = {
            dex-data.persistentVolumeClaim.claimName = "dex-data";
            dex-config.configMap.name = "dex";
          };

          securityContext = {
            runAsUser = 1001;
            runAsGroup = 1001;
            runAsNonRoot = true;
            fsGroup = 1001;
          };
        };
      };
    };

    v1.Service.dex.spec = {
      selector.app = "dex";
      ports = [{
        port = 80;
        targetPort = port;
      }];
    };

    "networking.k8s.io/v1".Ingress.dex-ingress = {
      metadata.annotations."cert-manager.io/cluster-issuer" = "letsencrypt";

      spec = {
        rules = [{
          inherit host;
          http.paths = [{
            path = "/";
            pathType = "Prefix";
            backend.service = { name = "dex"; port.number = 80; };
          }];
        }];

        tls = [{
          hosts = [ host ];
          secretName = "dex-ingress-tls";
        }];
      };
    };

    v1.ConfigMap.dex.data."config.yaml" = config;

    v1.Secret.ghcr-auth = {
      type = "kubernetes.io/dockerconfigjson";
      stringData.".dockerconfigjson" = "";
    };

    # Filled in from Vault.
    v1.Secret.dex.stringData = {
      DISCORD_CLIENT_SECRET = "";
    };

    # The apps' client secrets, apart from the Discord one so an app's
    # maintainer can be given theirs without it. Filled in from Vault.
    v1.Secret.dex-clients.stringData = {
      LEMON_CLIENT_SECRET = "";
      LIVE_CLIENT_SECRET = "";
      VOLUNTEERS_CLIENT_SECRET = "";
      WEBVIEW_CLIENT_SECRET = "";
    };

    # Signing keys and refresh tokens.
    v1.PersistentVolumeClaim.dex-data.spec = {
      accessModes = [ "ReadWriteOnce" ];
      resources.requests.storage = "1Gi";
    };
  };
}
