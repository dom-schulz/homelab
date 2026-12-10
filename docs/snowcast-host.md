# snowcast host access

The snowcast VM (`terraform/snowcast-host/`) serves the public internet through a Cloudflare Tunnel that it dials out to, so nothing needs to connect in except the admin. It holds app secrets, so it is kept off the LAN like a runner, and the LAN is kept off it.

| Direction | Allowed | Everything else |
|---|---|---|
| In | TCP 22 on `net1` from `10.10.20.1` (pve on `vmbr2`), and DHCP | Dropped |
| Out | DNS to the LAN resolver; public IPv4 (GitHub, Docker Hub, Cloudflare, weather APIs) | Private, NetBird/CGNAT and link-local IPv4 dropped; IPv6 rejected |

So the VM cannot reach pve, the controller, runners or anything on the LAN, and only pve's bridge address can open SSH.

## Admin path

```
workstation ── NetBird ──► proxmox-host (pve) ── vmbr2, masqueraded as 10.10.20.1 ──► 10.10.20.2:22
```

`terraform/netbird/` routes `10.10.20.2/32` through `proxmox-host` and allows only the admin workstation group to it, on TCP 22. Other NetBird peers get no access, and LAN hosts are dropped by the VM firewall. Deploys run over this SSH (`scripts/prod.sh` in snowcast).

The rules need the datacenter firewall on, as for runners (`docs/runner-isolation.md`).
