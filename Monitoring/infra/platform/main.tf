terraform {
  required_version = "= 1.13.11"
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "3.3.0"
    }
  }
}

variable "load_balancer_range" {
  type        = string
  description = "An unoccupied IPv4 range inside the kind Docker network."
}

provider "helm" {
  kubernetes = {
    config_path    = abspath("${path.module}/../../.state/kubeconfig")
    config_context = "kind-monitoring"
  }
}

resource "helm_release" "metallb" {
  name             = "metallb"
  repository       = "https://metallb.github.io/metallb"
  chart            = "metallb"
  version          = "0.16.2"
  namespace        = "metallb-system"
  create_namespace = true
  wait             = true
  timeout          = 600
  values = [yamlencode({
    speaker = { frr = { enabled = false } }
    frrk8s  = { enabled = false }
  })]
}

resource "helm_release" "addresses" {
  name       = "monitoring-addresses"
  chart      = "${path.module}/../../charts/addresses"
  namespace  = "metallb-system"
  depends_on = [helm_release.metallb]
  values     = [yamlencode({ addresses = [var.load_balancer_range] })]
}

variable "enable_argocd" {
  description = "Retain Argo CD for the original Codespace. The local lab uses Flux."
  type        = bool
  default     = true
}

moved {
  from = helm_release.argocd
  to   = helm_release.argocd[0]
}

resource "helm_release" "argocd" {
  count            = var.enable_argocd ? 1 : 0
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = "10.20.4"
  namespace        = "argocd"
  create_namespace = true
  wait             = true
  timeout          = 900
  values = [yamlencode({
    configs        = { params = { "server.insecure" = true } }
    dex            = { enabled = false }
    notifications  = { enabled = false }
    applicationSet = { enabled = false }
  })]
}

resource "helm_release" "registry" {
  name             = "registry"
  chart            = "${path.module}/../../charts/registry"
  namespace        = "registry"
  create_namespace = true
  wait             = true
  timeout          = 600
}

resource "helm_release" "kuma" {
  name             = "uptime-kuma"
  chart            = "${path.module}/../../charts/uptime-kuma"
  namespace        = "monitoring"
  create_namespace = true
  wait             = true
  timeout          = 600
}
