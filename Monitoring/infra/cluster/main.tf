terraform {
  required_version = "= 1.13.11"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "0.13.0"
    }
  }
}

locals {
  state_dir = abspath("${path.module}/../../.state")
}

provider "kind" {}

variable "node_image" {
  description = "Pinned kind node image for a single control plane hosting MetalLB, registry, Flux, Kuma and version workloads."
  type        = string
  default     = "kindest/node:v1.36.4@sha256:099e049362a1526b2db71494e1947aae99bd16290d7c895f2b7ea312e3cbfaed"
}

resource "kind_cluster" "monitoring" {
  name            = "monitoring"
  node_image      = var.node_image
  wait_for_ready  = true
  kubeconfig_path = "${local.state_dir}/kubeconfig"

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    node {
      role = "control-plane"

      extra_port_mappings {
        container_port = 30500
        host_port      = 5000
        listen_address = "127.0.0.1"
        protocol       = "TCP"
      }

      extra_mounts {
        host_path      = "${local.state_dir}/registry-hosts"
        container_path = "/etc/containerd/certs.d"
        read_only      = true
      }
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}

output "context" {
  value = kind_cluster.monitoring.context_name
}
