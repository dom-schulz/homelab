# Grafana dashboards

Dashboards and their folder on the monitoring host's Grafana (`monitoring/`), through its API. Datasources stay provisioned by `monitoring/` with fixed UIDs; the plan fails if either is missing.

Each `dashboards/*.json.tftpl` is one dashboard. `${prometheus_uid}` and `${loki_uid}` are filled in by Terraform; Grafana variables are written `$name` (not `${name}`) so `templatefile` leaves them alone. Keep each dashboard's `uid` fixed: it's the URL.

## Setup (once)

In Grafana: Administration → Users and access → Service accounts → Add (role Admin) → Add token. Then:

```sh
cp terraform.tfvars.example terraform.tfvars   # URL and token; gitignored
terraform init && terraform apply
```

## Changing a dashboard

Edit the template and apply. Or edit in the UI, then Export → Export as JSON (not "for sharing externally"), replace the file, swap the datasource UIDs back to `${prometheus_uid}`/`${loki_uid}`, and apply. A UI edit that isn't committed shows up in `terraform plan` and is overwritten by the next apply.

## What the dashboards expect

Labels the collector (Grafana Alloy on each host) must set:

| Dashboard | Source | Labels |
|---|---|---|
| Hosts | `prometheus.exporter.unix` (`node_*`) | `instance` = host name |
| Containers | `prometheus.exporter.cadvisor` (`container_*`) | `instance` = host name, `service` = Swarm service (from `container_label_com_docker_swarm_service_name`) |
| snowcast | Docker logs to Loki | `stack="snowcast"`, `service` = Swarm service, e.g. `snowcast_proxy` |
| snowcast users | Docker logs to Loki | as snowcast, `service="snowcast_api"` |

The snowcast request panels and the Visitors dashboard parse the proxy's JSON access log (snowcast `proxy/nginx.conf`; location from Cloudflare's visitor location headers); errors match the backend's `level=ERROR|WARN` and nginx's `[error]`. The users dashboard counts the API's `msg="user active" user_id=<id> new=<bool>` line (snowcast `internal/users`), one per signed-in page load. It carries only the users.id, not the email: look that up in snowcast's Postgres.
