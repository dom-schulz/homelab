# snowcast host

An Ubuntu 24.04 VM (VMID 930 by example; 2 vCPU, 2 GiB, 20 GB) that runs [snowcast](https://github.com/dom-schulz/snowcast) as a one-node Docker Swarm. Cloud-init installs Docker from Docker's apt repo, git and unattended-upgrades, creates the admin user with the keys in `admin-keys.pub` (key-only SSH), creates `/opt/snowcast` for that user and runs `docker swarm init`. Nothing else: snowcast's checkout, secrets and deploys are by hand (snowcast's README, "Production").

The VM is stateful (the Postgres volume), so Terraform never replaces it: `prevent_destroy` is set, and a new cloud image or changed user data is ignored. Cloud-init runs only at first boot; change keys on the host.

Access model and firewall: `docs/snowcast-host.md`.

## Address

`net0` on `vmbr0` takes DHCP for the internet. `net1` is on `vmbr2`, a bridge with no physical port that only pve (`10.10.20.1`) and this VM (`10.10.20.2`) are on, as `vmbr1` is for the controller. Swarm advertises `10.10.20.2`, which must never change; a static address on `vmbr0` would depend on a free spot outside the Xfinity gateway's DHCP pool, which it can't reliably reserve. It also gives SSH a single fixed source: NetBird traffic leaves pve masqueraded as `10.10.20.1`.

Swarm's default address pool, `10.0.0.0/8`, overlaps the LAN, so it is initialised with `10.78.0.0/16`.

## Before the first apply (on pve, once)

Add the bridge:

```sh
cp /etc/network/interfaces /etc/network/interfaces.bak-$(date +%F)
printf '\nauto vmbr2\niface vmbr2 inet static\n    address 10.10.20.1/24\n    bridge-ports none\n    bridge-stp off\n    bridge-fd 0\n' >> /etc/network/interfaces
ifreload -a
```

The Terraform token (`root@pam!terraform`) makes the same API calls as for `terraform/runner-template/`, plus one that needs a new grant: attaching `net1` (`POST /nodes/{node}/qemu`) needs `SDN.Use` on `/sdn/zones/localnetwork/vmbr2`.

```sh
pveum acl modify /sdn/zones/localnetwork/vmbr2 --tokens 'root@pam!terraform' --roles PVESDNUser
```

The controller's token gets nothing: the VM is outside `gha-runners`.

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

Unattended upgrades take security updates only: run `apt upgrade` for Docker, and reboot by hand for a new kernel.
