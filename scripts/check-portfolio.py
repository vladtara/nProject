"""Check the published examples without a running Kubernetes cluster."""

import subprocess
from pathlib import Path

import yaml


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def check_table():
    names = set()
    for line in Path("README.md").read_text().splitlines():
        if not line.startswith("| app"):
            continue
        name, prompt, description, link = line.strip("| ").split(" | ")
        require(name not in names and prompt and description, f"Invalid row for {name}")
        require(link.endswith(f"](yaml/{name})"), f"Wrong link for {name}")
        names.add(name)
    files = {path.name for path in Path("yaml").glob("*.yaml")}
    require(len(names) == 9 and names == files, f"Expected nine examples, mismatch {names ^ files}")
    print("Verified all nine README rows and links.")


def check_pods():
    for path in Path("yaml").glob("*.yaml"):
        doc = yaml.safe_load(path.read_text())
        if doc["kind"] != "Pod":
            continue
        spec = doc["spec"]
        volumes = {v["name"] for v in spec.get("volumes", [])}
        for container in spec["containers"]:
            ports = {p["name"] for p in container.get("ports", [])}
            for probe in ("livenessProbe", "readinessProbe"):
                if probe in container:
                    port = container[probe]["httpGet"]["port"]
                    require(port in ports, f"{path} has an unresolved {probe} port")
            for mount in container.get("volumeMounts", []):
                require(mount["name"] in volumes, f"{path} has an unresolved volume mount")


def check_route():
    pod = yaml.safe_load(Path("yaml/app.yaml").read_text())
    service = yaml.safe_load(Path("gateway/service.yaml").read_text())
    ingress = yaml.safe_load(Path("gateway/ingress.yaml").read_text())
    gateway, route = yaml.safe_load_all(Path("gateway/generated.yaml").read_text())
    rule = ingress["spec"]["rules"][0]
    path = rule["http"]["paths"][0]
    listener = gateway["spec"]["listeners"][0]
    spec = route["spec"]
    require(spec["parentRefs"][0]["name"] == gateway["metadata"]["name"], "Wrong Gateway")
    require(listener["hostname"] == rule["host"] in spec["hostnames"], "Hostname mismatch")
    match = spec["rules"][0]["matches"][0]["path"]
    require(match == {"type": "PathPrefix", "value": path["path"]}, "Path mismatch")
    source = path["backend"]["service"]
    target = spec["rules"][0]["backendRefs"][0]
    port = service["spec"]["ports"][0]
    require(source["name"] == service["metadata"]["name"] == target["name"], "Wrong Service")
    require(source["port"]["number"] == port["port"] == target["port"], "Wrong Service port")
    require(service["spec"]["selector"].items() <= pod["metadata"]["labels"].items(), "Wrong Pod")
    require(port["targetPort"] == pod["spec"]["containers"][0]["ports"][0]["name"], "Wrong targetPort")
    print("Verified Pod references and the Ingress and HTTPRoute paths to the same Pod.")


if __name__ == "__main__":
    check_table()
    validate = ["kubeconform", "-strict", "-summary", "-kubernetes-version", "1.34.0"]
    subprocess.run(validate + ["yaml/", "gateway/ingress.yaml", "gateway/service.yaml"], check=True)
    schema = ("https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/"
              "{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json")
    subprocess.run(validate + ["-schema-location", schema, "gateway/generated.yaml"], check=True)
    check_pods()
    check_route()
