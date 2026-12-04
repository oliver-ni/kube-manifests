{ ... }:

{
  namespaces.checkmate.resources = {
    "apps/v1".Deployment.checkmate.spec = {
      # The primary also runs the check scheduler; a second replica would double every check.
      replicas = 1;
      strategy.type = "Recreate";
      selector.matchLabels.app = "checkmate";
      template = {
        metadata.labels.app = "checkmate";
        spec.containers.checkmate = {
          image = "ghcr.io/bluewave-labs/checkmate:v4.1.0";
          ports = [{ containerPort = 52345; }];
          envFrom = [
            { secretRef.name = "checkmate"; }
            { configMapRef.name = "checkmate"; }
          ];
          readinessProbe.httpGet = { path = "/readyz"; port = 52346; };
          livenessProbe.httpGet = { path = "/livez"; port = 52346; };
        };
      };
    };

    "apps/v1".Deployment.mongodb.spec = {
      replicas = 1;
      strategy.type = "Recreate";
      selector.matchLabels.app = "mongodb";
      template = {
        metadata.labels.app = "mongodb";
        spec = {
          containers.mongodb = {
            image = "mongo:8.0";
            # The cluster is IPv6-only; mongod ignores IPv6 without --ipv6.
            args = [ "--quiet" "--bind_ip_all" "--ipv6" ];
            ports = [{ containerPort = 27017; }];
            volumeMounts = [{ name = "mongodb-data"; mountPath = "/data/db"; }];
          };
          volumes.mongodb-data.persistentVolumeClaim.claimName = "mongodb-data";
        };
      };
    };

    v1.PersistentVolumeClaim.mongodb-data.spec = {
      accessModes = [ "ReadWriteOnce" ];
      resources.requests.storage = "8Gi";
    };

    v1.ConfigMap.checkmate.data = {
      CLIENT_HOST = "https://checkmate.hfym.co";
      DB_CONNECTION_STRING = "mongodb://mongodb:27017/uptime_db";
      NODE_ENV = "production";
    };

    v1.Secret.checkmate.stringData = {
      JWT_SECRET = "";
      ENCRYPTION_KEY = "";
    };

    v1.Service.mongodb.spec = {
      selector.app = "mongodb";
      ports = [{ port = 27017; }];
    };

    v1.Service.checkmate.spec = {
      selector.app = "checkmate";
      ports = [{ port = 80; targetPort = 52345; }];
    };

    "networking.k8s.io/v1".Ingress.checkmate-ingress = {
      metadata.annotations."cert-manager.io/cluster-issuer" = "letsencrypt";
      spec = {
        rules = [{
          host = "checkmate.hfym.co";
          http.paths = [{
            path = "/";
            pathType = "Prefix";
            backend.service = { name = "checkmate"; port.number = 80; };
          }];
        }];
        tls = [{
          hosts = [ "checkmate.hfym.co" ];
          secretName = "checkmate-ingress-tls";
        }];
      };
    };
  };
}
