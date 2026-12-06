# OIDC provider at id.berkeley.mt. The Dex config, the permission map and the
# Discord helper live in berkeleymt/id.berkeley.mt, which builds the image.

{ ... }:

let
  host = "id.berkeley.mt";
  port = 5556;
in
{
  namespaces.bmt-auth.resources = {
    "apps/v1".Deployment.dex.spec = {
      replicas = 1;
      strategy.type = "Recreate";
      selector.matchLabels.app = "dex";

      template = {
        metadata.labels.app = "dex";

        spec = {
          # One image, run twice: Dex and its Discord helper.
          containers.dex = {
            image = "ghcr.io/berkeleymt/id.berkeley.mt:latest";
            imagePullPolicy = "Always";
            ports = [{ containerPort = port; }];
            envFrom = [{ secretRef.name = "dex"; }];

            volumeMounts = [{
              name = "dex-data";
              mountPath = "/var/dex";
            }];

            readinessProbe.httpGet = { path = "/healthz"; inherit port; };
          };

          containers.discord-userinfo = {
            image = "ghcr.io/berkeleymt/id.berkeley.mt:latest";
            imagePullPolicy = "Always";
            command = [ "python3" "/app/app.py" ];
          };

          imagePullSecrets = [{ name = "ghcr-auth"; }];

          volumes.dex-data.persistentVolumeClaim.claimName = "dex-data";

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

    v1.Secret.ghcr-auth = {
      type = "kubernetes.io/dockerconfigjson";
      stringData.".dockerconfigjson" = "";
    };

    # Filled in from Vault.
    v1.Secret.dex.stringData = {
      DISCORD_CLIENT_SECRET = "";
    };

    # Signing keys and refresh tokens.
    v1.PersistentVolumeClaim.dex-data.spec = {
      accessModes = [ "ReadWriteOnce" ];
      resources.requests.storage = "1Gi";
    };
  };
}
