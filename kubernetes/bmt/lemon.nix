{ ... }:

let
  env = {
    DB_USER.valueFrom.secretKeyRef = { name = "lemon-postgres-app"; key = "username"; };
    DB_PASS.valueFrom.secretKeyRef = { name = "lemon-postgres-app"; key = "password"; };
    DATABASE_URL.value = "postgresql://$(DB_USER):$(DB_PASS)@lemon-postgres-rw:5432/proctor";
  };
  appImage = "ghcr.io/berkeleymt/proctor-suite-app:latest";
in
{
  namespaces.lemon.resources = {
    "postgresql.cnpg.io/v1".Cluster.lemon-postgres.spec = {
      instances = 1;
      imageName = "ghcr.io/cloudnative-pg/postgresql:17";
      bootstrap.initdb.database = "proctor";
      storage.size = "8Gi";
    };

    "apps/v1".Deployment.lemon.spec = {
      replicas = 1;
      strategy.type = "Recreate";
      selector.matchLabels.app = "lemon";
      template = {
        metadata.labels.app = "lemon";
        spec = {
          initContainers.migrate = {
            inherit env;
            image = appImage;
            imagePullPolicy = "Always";
            command = [ "/app/.venv/bin/alembic" "upgrade" "head" ];
          };

          containers.app = {
            inherit env;
            image = appImage;
            imagePullPolicy = "Always";
            ports = [{ containerPort = 8000; }];
            envFrom = [
              { configMapRef.name = "lemon"; }
              { secretRef.name = "lemon"; }
            ];
            readinessProbe.httpGet = { path = "/readyz"; port = 8000; };
            livenessProbe.httpGet = { path = "/healthz"; port = 8000; };
            resources = {
              limits = { memory = "2Gi"; };
              requests = { cpu = "500m"; memory = "1Gi"; };
            };
          };

          containers.web = {
            image = "ghcr.io/berkeleymt/proctor-suite-web:latest";
            imagePullPolicy = "Always";
            ports = [{ containerPort = 80; }];
            env = {
              SITE_ADDRESS.value = ":80";
              APP_UPSTREAM.value = "localhost:8000";
              TRUSTED_PROXIES.value = "private_ranges";
            };
            resources = {
              limits = { memory = "512Mi"; };
              requests = { cpu = "100m"; memory = "64Mi"; };
            };
          };

          imagePullSecrets = [{ name = "ghcr-auth"; }];
        };
      };
    };

    v1.Secret.ghcr-auth = {
      type = "kubernetes.io/dockerconfigjson";
      stringData.".dockerconfigjson" = "";
    };

    v1.ConfigMap.lemon.data = {
      APP_NAME = "Lemon";
      APP_ICON = "/logo.png";
      GOOGLE_CLIENT_ID = "1017841796593-36c550q89d5sqtst13p2ufjf9076kkis.apps.googleusercontent.com";
    };

    v1.Secret.lemon.stringData = {
      ROOM_PASSWORD = "";
      ADMIN_EMAILS = "";
      CONTESTDOJO_API_TOKEN = "";
      CONTESTDOJO_EVENT_ID = "";
    };

    v1.Service.lemon.spec = {
      selector.app = "lemon";
      ports = [{
        port = 80;
        targetPort = 80;
      }];
    };

    "networking.k8s.io/v1".Ingress.lemon-ingress = {
      metadata.annotations = {
        "cert-manager.io/cluster-issuer" = "letsencrypt";
        "nginx.ingress.kubernetes.io/proxy-body-size" = "2m";
        "nginx.ingress.kubernetes.io/proxy-buffering" = "off";
        "nginx.ingress.kubernetes.io/proxy-read-timeout" = "3600";
      };
      spec = {
        rules = [{
          host = "lemon.berkeley.mt";
          http.paths = [{
            path = "/";
            pathType = "Prefix";
            backend.service = { name = "lemon"; port.number = 80; };
          }];
        }];
        tls = [{
          hosts = [ "lemon.berkeley.mt" ];
          secretName = "lemon-ingress-tls";
        }];
      };
    };
  };
}
