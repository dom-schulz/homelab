# snowcast host access

The snowcast VM (`terraform/snowcast-host/`) serves the public internet through a Cloudflare Tunnel that it dials out to, so nothing needs to connect in except the admin and deploys. It holds app secrets, so it is kept off the LAN like a runner, and the LAN is kept off it.

| Direction | Allowed | Everything else |
|---|---|---|
| In | TCP 22 on `net1` from `10.10.20.1` (pve, the admin path) and `10.10.20.100-109` (runners); DHCP; TCP 8080 on `net0` from `perf_source`, only while set | Dropped |
| Out | DNS to the LAN resolver; public IPv4 (GitHub, Docker Hub, Cloudflare, weather APIs) | Private, NetBird/CGNAT and link-local IPv4 dropped; IPv6 rejected |

So the VM cannot reach pve, the controller, runners or anything on the LAN.

## Admin path

```
workstation ── NetBird ──► proxmox-host (pve) ── vmbr2, masqueraded as 10.10.20.1 ──► 10.10.20.2:22
```

`terraform/netbird/` routes `10.10.20.2/32` through `proxmox-host` and allows only the admin workstation group to it, on TCP 22. Other NetBird peers get no access, and LAN hosts are dropped by the VM firewall.

## Runner deploys

Runner VMs also have `net1` on `vmbr2`; the controller gives VMID 9200+n `10.10.20.(100+n)`. Their firewall allows `10.10.20.2:22` and nothing else there (`docs/runner-isolation.md`).

The deploy key in snowcast's `production` environment logs in as the admin user, pinned in `authorized_keys` to one command:

```
restrict,command="/opt/snowcast/scripts/prod.sh ssh" ssh-ed25519 AAAA... snowcast-deploy
```

That accepts only `release <sha> <image digests>` for a commit on `origin/main` (snowcast's `prod.sh`); no shell, PTY or forwarding.

`deploy_public_key` adds the line at first boot. To add or rotate it later, edit `~/.ssh/authorized_keys` on the host, then replace the environment's private key.

The rules need the datacenter firewall on, as for runners (`docs/runner-isolation.md`).
