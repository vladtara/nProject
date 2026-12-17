"""Select a small unused MetalLB range inside the Docker kind bridge."""
import ipaddress
import json
import sys

network = json.load(sys.stdin)[0]
config = next(c for c in network["IPAM"]["Config"] if ":" not in c["Subnet"])
subnet = ipaddress.ip_network(config["Subnet"])
occupied = {ipaddress.ip_address(config["Gateway"])}
occupied.update(ipaddress.ip_interface(c["IPv4Address"]).ip
                for c in network["Containers"].values() if c.get("IPv4Address"))
first, last = subnet.broadcast_address - 32, subnet.broadcast_address - 17
if first <= subnet.network_address or any(first <= ip <= last for ip in occupied):
    sys.exit("Insufficient free addresses for MetalLB")
print(f"{first}-{last}")
