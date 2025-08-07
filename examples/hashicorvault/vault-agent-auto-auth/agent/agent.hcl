pid_file = "./pidfile"

vault {
        address = "http://127.0.0.1:8200"
}

auto_auth {
  method "approle" {
    mount_path = "auth/approle"
    config = {
      role_id_file_path = "./role-id"
      secret_id_file_path = "./secret-id"
      remove_secret_id_file_after_reading = false
    }
  }

  sink "file" {
    config = {
      path = "/tmp/.vault-token"
    }
  }
}

template_config {
  exit_on_retry_failure = true
  static_secret_render_interval = "10s"
}

template {
  source      = "./dbcredential.kv.ctmpl"
  destination = "/tmp/db.credential"
}

template {
  source      = "./secrets.kv.ctmpl"
  destination = "/tmp/secret.credential"
}