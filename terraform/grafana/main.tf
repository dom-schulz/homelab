# Datasources are provisioned by monitoring/ with fixed UIDs; looking them up
# fails the plan if one is missing instead of creating dashboards with no data.
data "grafana_data_source" "prometheus" {
  uid = "prometheus"
}

data "grafana_data_source" "loki" {
  uid = "loki"
}

resource "grafana_folder" "homelab" {
  uid   = "homelab"
  title = "Homelab"
}

# Every dashboards/*.json.tftpl, keyed by file name. Templates use ${...} only
# for these datasource UIDs; Grafana variables are written $name.
resource "grafana_dashboard" "this" {
  for_each = fileset("${path.module}/dashboards", "*.json.tftpl")

  folder    = grafana_folder.homelab.uid
  overwrite = true
  config_json = templatefile("${path.module}/dashboards/${each.value}", {
    prometheus_uid = data.grafana_data_source.prometheus.uid
    loki_uid       = data.grafana_data_source.loki.uid
  })
}
