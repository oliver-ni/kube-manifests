{ lib, ... }:

let
  # One instance per team: Checkmate holds a single hunt and a single puzzle list.
  teams = [ "ec1" "ec2" "ec3" ];
  host = team: "${team}.checkmate.hfym.co";
  image = "ghcr.io/oliver-ni/checkmate:3319364738e7d3d68803de650696a8a0feb47ebf";

  instance = team:
    let
      name = "checkmate-${team}";
      env = {
        CHECKMATE_HOSTNAME.value = host team;
        REDIS_HOST.value = "${name}-redis";
        POSTGRES_HOST.valueFrom.secretKeyRef = { name = "${name}-postgres-app"; key = "host"; };
        POSTGRES_DB.valueFrom.secretKeyRef = { name = "${name}-postgres-app"; key = "dbname"; };
        POSTGRES_USER.valueFrom.secretKeyRef = { name = "${name}-postgres-app"; key = "username"; };
        POSTGRES_PASSWORD.valueFrom.secretKeyRef = { name = "${name}-postgres-app"; key = "password"; };
      };
      volumeMounts = [
        { name = "secrets"; mountPath = "/app/SECRETS.yaml"; subPath = "SECRETS.yaml"; }
        { name = "secrets"; mountPath = "/app/credentials/drive-credentials.json"; subPath = "drive-credentials.json"; }
      ];
    in
    {
      "postgresql.cnpg.io/v1".Cluster."${name}-postgres".spec = {
        instances = 1;
        bootstrap.initdb = {
          database = "checkmate";
          # HuntConfig uses HStoreField; creating the extension needs superuser.
          postInitApplicationSQL = [ "CREATE EXTENSION IF NOT EXISTS hstore" ];
        };
        storage.size = "4Gi";
      };

      "apps/v1".Deployment."${name}-redis".spec = {
        selector.matchLabels.app = "${name}-redis";
        template = {
          metadata.labels.app = "${name}-redis";
          spec.containers.redis = {
            image = "redis:8.4.0";
            args = [ "--bind" "::" "--protected-mode" "no" ];
            ports = [{ containerPort = 6379; }];
          };
        };
      };

      v1.Service."${name}-redis".spec = {
        selector.app = "${name}-redis";
        ports = [{ port = 6379; }];
      };

      # Redis has no password, so only this team's Checkmate pod may reach it.
      "cilium.io/v2".CiliumNetworkPolicy."${name}-redis".spec = {
        endpointSelector.matchLabels.app = "${name}-redis";
        ingress = [{ fromEndpoints = [{ matchLabels.app = name; }]; }];
      };

      "apps/v1".Deployment.${name}.spec = {
        # Celery beat and the channels master worker run inside the pod and must be single.
        replicas = 1;
        strategy.type = "Recreate";
        selector.matchLabels.app = name;
        template = {
          metadata.labels.app = name;
          spec = {
            initContainers.migrate = {
              inherit image env volumeMounts;
              command = [ "/app/backend/manage.py" "migrate" ];
            };
            containers.checkmate = {
              inherit image env volumeMounts;
              ports = [{ containerPort = 8000; }];
              # Django rejects probe requests by Host header, so probe the port.
              readinessProbe.tcpSocket.port = 8000;
              livenessProbe.tcpSocket.port = 8000;
            };
            volumes = [{ name = "secrets"; secret.secretName = name; }];
            imagePullSecrets = [{ name = "ghcr-auth"; }];
          };
        };
      };

      v1.Secret.${name}.stringData = {
        "SECRETS.yaml" = "";
        "drive-credentials.json" = "";
      };

      v1.Service.${name}.spec = {
        selector.app = name;
        ports = [{ port = 80; targetPort = 8000; }];
      };

      "networking.k8s.io/v1".Ingress."${name}-ingress" = {
        metadata.annotations."cert-manager.io/cluster-issuer" = "letsencrypt";
        spec = {
          rules = [{
            host = host team;
            http.paths = [{
              path = "/";
              pathType = "Prefix";
              backend.service = { inherit name; port.number = 80; };
            }];
          }];
          tls = [{
            hosts = [ (host team) ];
            secretName = "${name}-ingress-tls";
          }];
        };
      };
    };
in
{
  namespaces.checkmate.resources = lib.mkMerge (map instance teams ++ [{
    v1.Secret.ghcr-auth = {
      type = "kubernetes.io/dockerconfigjson";
      stringData.".dockerconfigjson" = "";
    };
  }]);
}
