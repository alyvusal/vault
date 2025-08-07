ui            = true
disable_mlock = true

cluster_name = "vaultlab"
api_addr     = "http://127.0.0.1:8200"
cluster_addr = "http://127.0.0.1:8200"

default_lease_ttl = "168h"
max_lease_ttl     = "720h"

backend "file" {
  path = "/vault/file"
}

# HTTP listener
listener "tcp" {
  tls_disable        = true
  address            = "0.0.0.0:8200"
  cluster_address    = "0.0.0.0:8200"
}

telemetry {
  prometheus_retention_time = "30s"
  disable_hostname          = true
}
