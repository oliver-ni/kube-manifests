{ ... }:

let
  roleBinding = saName: roleName: {
    subjects = [{
      kind = "ServiceAccount";
      name = saName;
      namespace = "users";
    }];
    roleRef = {
      kind = "ClusterRole";
      name = roleName;
      apiGroup = "rbac.authorization.k8s.io";
    };
  };
in
{
  namespaces.users.resources = {
    v1.ServiceAccount.iancheung = { };
    v1.ServiceAccount.landrew = { };
    v1.ServiceAccount.toraora = { };

    "rbac.authorization.k8s.io/v1".ClusterRoleBinding.iancheung = roleBinding "iancheung" "view";
    "rbac.authorization.k8s.io/v1".ClusterRoleBinding.landrew = roleBinding "landrew" "view";
    "rbac.authorization.k8s.io/v1".ClusterRoleBinding.toraora = roleBinding "toraora" "view";
  };

  namespaces.bmt.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.landrew = roleBinding "landrew" "admin";
  };

  namespaces.atomicgrader.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.landrew = roleBinding "landrew" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.bmt-auth.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.bmt-webview.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.jhmt-webview.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.bmt-jirav.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.bmt-guts-scoreboard.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.bmt-volunteers.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.bmt-contestdojo-verifier-bot.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.bmt-discord-bot.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.bmt-ops-dashboard.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.bmt-outline.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.bmt-stickers.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.bmt-vaultwarden.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
  };

  namespaces.checkmate.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.devin-discord.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.icmt-webview.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.lemon.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.iancheung = roleBinding "iancheung" "admin";
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };

  namespaces.toraora.resources = {
    "rbac.authorization.k8s.io/v1".RoleBinding.toraora = roleBinding "toraora" "admin";
  };
}
