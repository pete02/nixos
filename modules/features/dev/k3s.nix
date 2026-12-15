{...}: {
  flake.nixosModules.dev-k3s = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cfg = config.k3s;

    isFirst = cfg.role == "init";
    isQuorum = cfg.role == "quorum";
  in {
    options.k3s = {
      enable = lib.mkEnableOption "k3s cluster node";

      role = lib.mkOption {
        type = lib.types.enum ["init" "server" "quorum"];
        default = "init";
        description = ''
          init:   first node, creates the cluster.
          server: joins the cluster, runs control plane and workloads.
          quorum: joins the cluster as an etcd voter only.
        '';
      };

      serverAddr = lib.mkOption {
        type = lib.types.str;
        default = "";
        example = "https://10.0.0.10:6443";
        description = "Server to join. Not used by the init node.";
      };

      tokenSecret = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "k3s/token";
        description = "Name of the sops secret holding the shared cluster token.";
      };

      disable = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = ["traefik" "servicelb"];
        description = "Bundled components to leave out. Keep equal on all servers.";
      };

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Open the ports the nodes need to reach each other.";
      };

      extraFlags = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        example = ["--node-ip=10.0.0.10"];
        description = "Additional k3s server flags.";
      };

      longhorn = {
        enable = lib.mkEnableOption "Longhorn replicated storage on this node";

        version = lib.mkOption {
          type = lib.types.str;
          default = "1.13.0";
          description = "Longhorn Helm chart version. Keep equal on all nodes.";
        };

        replicas = lib.mkOption {
          type = lib.types.ints.positive;
          default = 2;
          description = "Number of copies of each volume.";
        };
      };

      client = {
        enable = lib.mkEnableOption "kubectl access to the k3s cluster";

        kubeconfigSecret = lib.mkOption {
          type = lib.types.str;
          default = "k3s/kubeconfig";
          description = "Name of the sops secret holding the kubeconfig.";
        };
      };
    };

    config = lib.mkMerge [
      (lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = !isFirst -> cfg.serverAddr != "" && cfg.tokenSecret != null;
            message = "k3s: role '${cfg.role}' needs both k3s.serverAddr and k3s.tokenSecret";
          }
        ];

        sops.secrets = lib.mkIf (cfg.tokenSecret != null) {
          ${cfg.tokenSecret} = {};
        };

        services.k3s = {
          enable = true;
          role = "server";
          clusterInit = isFirst;
          serverAddr = lib.mkIf (!isFirst) cfg.serverAddr;
          tokenFile =
            lib.mkIf (cfg.tokenSecret != null)
            config.sops.secrets.${cfg.tokenSecret}.path;

          extraFlags =
            map (name: "--disable=${name}") cfg.disable
            ++ lib.optionals isQuorum [
              "--disable-apiserver"
              "--disable-controller-manager"
              "--disable-scheduler"
              "--node-taint=node-role.kubernetes.io/etcd=true:NoExecute"
            ]
            ++ cfg.extraFlags;
        };

        networking.firewall = lib.mkIf cfg.openFirewall {
          allowedTCPPorts = [
            6443 # Kubernetes API
            2379 # etcd clients
            2380 # etcd peers
            10250 # kubelet metrics
          ];
          allowedUDPPorts = [
            8472 # flannel VXLAN
          ];
          trustedInterfaces = ["cni0" "flannel.1"];
        };
      })

      (lib.mkIf (cfg.enable && cfg.longhorn.enable) {
        services.openiscsi = {
          enable = true;
          name = "iqn.2016-04.com.open-iscsi:${config.networking.hostName}";
        };

        boot.supportedFilesystems = ["nfs"];
        environment.systemPackages = [pkgs.nfs-utils];

        # Longhorn looks for host tools in FHS paths.
        systemd.tmpfiles.rules = [
          "L+ /usr/local/bin - - - - /run/current-system/sw/bin/"
        ];

        # Otherwise local-path is a second default storage class.
        services.k3s.extraFlags = ["--disable=local-storage"];
      })

      (lib.mkIf cfg.client.enable {
        environment.systemPackages = [
          pkgs.kubectl
          pkgs.k9s
          pkgs.kubernetes-helm
        ];

        sops.secrets.${cfg.client.kubeconfigSecret}.owner = config.username;

        environment.sessionVariables.KUBECONFIG =
          config.sops.secrets.${cfg.client.kubeconfigSecret}.path;
      })
    ];
  };
}
