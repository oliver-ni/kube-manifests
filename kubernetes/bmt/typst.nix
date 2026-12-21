# The Typst editor (berkeleymt/typst-editor) at typst.berkeley.mt.
#
# Sign-in goes through id.berkeley.mt as the `typst` client (dex.nix), so
# OIDC_CLIENT_SECRET here must match TYPST_CLIENT_SECRET in `dex-clients`.

{ ... }:

let
  host = "typst.berkeley.mt";
  port = 3000;
in
{
  namespaces.bmt-typst.resources = {
    "postgresql.cnpg.io/v1".Cluster.postgres.spec = {
      instances = 1;
      imageName = "ghcr.io/cloudnative-pg/postgresql:17";
      bootstrap.initdb.database = "typst";
      storage.size = "4Gi";
    };

    "apps/v1".Deployment.typst.spec = {
      # The server holds live editing sessions in memory, so only one runs.
      replicas = 1;
      strategy.type = "Recreate";
      selector.matchLabels.app = "typst";
      template = {
        metadata.labels.app = "typst";
        spec = {
          containers.typst = {
            image = "ghcr.io/berkeleymt/typst-editor:latest";
            imagePullPolicy = "Always";
            ports = [{ containerPort = port; }];
            env = {
              PUBLIC_URL.value = "https://${host}";
              DB_USER.valueFrom.secretKeyRef = { name = "postgres-app"; key = "username"; };
              DB_PASS.valueFrom.secretKeyRef = { name = "postgres-app"; key = "password"; };
              DATABASE_URL.value = "postgres://$(DB_USER):$(DB_PASS)@postgres-rw:5432/typst";
            };
            envFrom = [{ secretRef.name = "typst"; }];
            readinessProbe.httpGet = { path = "/readyz"; inherit port; };
            livenessProbe.httpGet = { path = "/healthz"; inherit port; };
            resources = {
              limits = { memory = "1Gi"; };
              requests = { cpu = "100m"; memory = "128Mi"; };
            };
          };
          imagePullSecrets = [{ name = "ghcr-auth"; }];
        };
      };
    };

    v1.Service.typst.spec = {
      selector.app = "typst";
      ports = [{
        port = 80;
        targetPort = port;
      }];
    };

    # Filled in from Vault.
    v1.Secret.typst.stringData = {
      OIDC_CLIENT_SECRET = "";
      # 32 random bytes, base64 (`openssl rand -base64 32`).
      SECRET_KEY = "";
    };

    v1.Secret.ghcr-auth = {
      type = "kubernetes.io/dockerconfigjson";
      stringData.".dockerconfigjson" = "";
    };

    "networking.k8s.io/v1".Ingress.typst-ingress = {
      metadata.annotations = {
        "cert-manager.io/cluster-issuer" = "letsencrypt";
        # Live editing runs over a long-lived websocket.
        "nginx.ingress.kubernetes.io/proxy-read-timeout" = "3600";
      };
      spec = {
        rules = [{
          inherit host;
          http.paths = [{
            path = "/";
            pathType = "Prefix";
            backend.service = { name = "typst"; port.number = 80; };
          }];
        }];
        tls = [{
          hosts = [ host ];
          secretName = "typst-ingress-tls";
        }];
      };
    };
  };
}
