# snowcast host

An Ubuntu 24.04 VM (2 vCPU, 3 GiB, 20 GB) for [snowcast](https://github.com/dom-schulz/snowcast)'s one-node Docker Swarm. Cloud-init installs Docker, git and unattended-upgrades, adds the admin user with `admin-keys.pub` (key-only SSH), creates `/opt/snowcast` and runs `docker swarm init`. The checkout and secrets are by hand; releases pull images built by snowcast's CI (its README, "Production").

The VM is stateful (the Postgres volume), so Terraform never replaces it: `prevent_destroy` is set, and a new cloud image or changed user data is ignored. Cloud-init runs only at first boot; change keys on the host.

Access model, firewall and the runners' deploy key (`deploy_public_key`): `docs/snowcast-host.md`.

## Address

`net0` (`vmbr0`, DHCP) is for the internet. `net1` is on `vmbr2`, a host-only bridge with just pve (`10.10.20.1`) and this VM (`10.10.20.2`), like the controller's `vmbr1`. Swarm advertises `10.10.20.2`, which must never change, and the Xfinity gateway can't reliably reserve a LAN address. Swarm's default pool (`10.0.0.0/8`) overlaps the LAN, so it uses `10.78.0.0/16`.

## Before the first apply (on pve, once)

Add the bridge to the end of `/etc/network/interfaces`, then `ifreload -a`:

```
auto vmbr2
iface vmbr2 inet static
    address 10.10.20.1/24
    bridge-ports none
    bridge-stp off
    bridge-fd 0
    post-up iptables -t nat -I POSTROUTING 1 -m physdev --physdev-is-bridged -j RETURN
    pre-down iptables -t nat -D POSTROUTING -m physdev --physdev-is-bridged -j RETURN
```

The two `iptables` lines keep NetBird from masquerading admin SSH twice. Its rule (`! -o lo`, by packet mark) matches again when the packet crosses the VM's firewall bridge, which has its own conntrack zone, and rewrites the source to pve's LAN address; the VM then replies out `net0` and the connection hangs. Bridged traffic never needs NAT on pve.

The Terraform token (`root@pam!terraform`) makes the same API calls as for `terraform/runner-template/`, plus one that needs a new grant: attaching `net1` (`POST /nodes/{node}/qemu`) needs `SDN.Use` on `/sdn/zones/localnetwork/vmbr2`.

```sh
pveum acl modify /sdn/zones/localnetwork/vmbr2 --tokens 'root@pam!terraform' --roles PVESDNUser
pveum acl modify /sdn/zones/localnetwork/vmbr2 --tokens 'root@pam!terraform' --roles TerraformAcl   # for terraform/proxmox-access
```

The same grant covers `terraform/runner-template/`, whose template also has a NIC on `vmbr2`. The controller's token gets nothing on this VM (it is outside `gha-runners`).

## Create

```sh
cd terraform/snowcast-host
cp terraform.tfvars.example terraform.tfvars   # fill in
terraform init
terraform plan    # expect: image download, snippet, VM, firewall options and rules
terraform apply
```

Then apply `terraform/netbird/` (adds the `snowcast` resource and SSH policy).

## Verify

From the workstation:

```sh
ssh ubuntu@10.10.20.2 cloud-init status --wait
ssh ubuntu@10.10.20.2 docker info --format '{{.Swarm.LocalNodeState}} {{.Swarm.NodeAddr}}'   # active 10.10.20.2
```

On the VM, the internet works and nothing local does:

```sh
curl -sSo /dev/null -w '%{http_code}\n' https://github.com   # 200
nc -vz -w 5 <pve LAN IP> 22          # times out
nc -vz -w 5 10.10.20.1 22            # times out
nc -vz -w 5 10.10.10.1 8006          # times out
```

## Perf mode

snowcast's `scripts/prod.sh perf on` publishes its proxy on port 8080. To load test from one LAN machine, set `perf_source` to its address and apply; unset it and apply again when done. Nothing else on the LAN can reach the VM either way.

Unattended upgrades take security updates only: run `apt upgrade` for Docker, and reboot by hand for a new kernel.
