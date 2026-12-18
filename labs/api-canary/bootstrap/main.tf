terraform {
  required_version = "= 1.13.11"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "0.13.0"
    }
  }
}

provider "kind" {}

variable "workers" {
  description = "Optional workers. Co-locate the demo services on one node by default."
  type        = number
  default     = 0
}

# One Linux node hosts Flux, the OCI registry and the two API releases.
# Budget 4 CPUs and 6 GiB available memory. Database and registry data are ephemeral.
# No host ports or ingress. Only kubectl port-forward exposes the guarded API.
resource "kind_cluster" "lab" {
  name            = "np-api-canary"
  node_image      = "kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5"
  wait_for_ready  = true
  kubeconfig_path = abspath("${path.module}/../.state/kubeconfig")

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"
    node {
      role = "control-plane"
    }
    dynamic "node" {
      for_each = range(var.workers)
      content {
        role = "worker"
      }
    }
  }
}

output "context" {
  description = "Expected kubectl context for this isolated lab."
  value       = kind_cluster.lab.context_name
}
