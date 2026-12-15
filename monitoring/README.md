# Monitoring

Grafana, Loki and Prometheus under Docker Compose on a standalone Ubuntu server on the LAN. Hosts push logs and metrics with Grafana Alloy; nothing is scraped across the network.

| Service | Role | Host port |
|---|---|---|
| grafana | Dashboards and queries; Loki and Prometheus datasources provisioned | 3000 |
| loki | Logs; single binary, filesystem storage | none |
| prometheus | Metrics; remote-write receiver, scrapes only itself | none |
| proxy | nginx with basic auth in front of the push paths only | 3100 (Loki push), 9090 (remote write) |

The proxy forwards only `/loki/api/v1/push` and `/api/v1/write`; everything else is 404, so queries go through Grafana. Ports bind to `BIND_ADDRESS` (default `0.0.0.0`).

Retention is 15 days for both: Loki's compactor deletes old chunks (`loki.yml`), Prometheus uses `--storage.tsdb.retention.time=15d`. Data lives in the `grafana`, `loki` and `prometheus` volumes.

Memory limits total about 1.5 GB (Grafana, Loki and Prometheus 512 MB each, proxy 32 MB), with `GOMEMLIMIT` below the container limit so Loki and Prometheus collect garbage before being killed.

## Deploy

The server needs Docker Engine with the Compose plugin, rsync, and an SSH user in the `docker` group.

```sh
cp monitoring/env.example ~/.config/homelab/monitoring.env   # fill in, then chmod 600
scripts/deploy-monitoring.sh user@<monitoring host>
```

The script syncs `monitoring/` to `/opt/monitoring`, installs the env file as `.env` (0600), pulls, runs `docker compose up -d --remove-orphans`, restarts the stack if any file changed, and prints `docker compose ps`. Safe to rerun.

Grafana has no TLS and anonymous access is off: reach it only over the LAN or NetBird, never port-forwarded.

## Pushing from a host

Alloy on the snowcast VM (or any host) sends logs to Loki and metrics by remote write, with the `PUSH_USER`/`PUSH_PASSWORD` pair:

```alloy
loki.write "monitoring" {
  endpoint {
    url = "http://<monitoring host>:3100/loki/api/v1/push"
    basic_auth {
      username = "push"
      password = sys.env("MONITORING_PUSH_PASSWORD")
    }
  }
}

prometheus.remote_write "monitoring" {
  endpoint {
    url = "http://<monitoring host>:9090/api/v1/write"
    basic_auth {
      username = "push"
      password = sys.env("MONITORING_PUSH_PASSWORD")
    }
  }
}
```

The push is plain HTTP, so the password crosses the LAN unencrypted; keep pushes on the LAN or NetBird.

The snowcast VM drops outbound traffic to private addresses (`docs/snowcast-host.md`), so its firewall needs an allow rule for the monitoring host's TCP 3100 and 9090 before Alloy there can push.

## Dashboards

JSON files in `grafana/dashboards/` are provisioned read-only (subfolders become Grafana folders). Build a dashboard in the UI, export it as JSON, and commit it there.
