docker exec -it vault sh
  export VAULT_ADDR=http://127.0.0.1:8200
  vault kv enable-versioning secret/
  # create and and check secret
  vault kv put secret/applications/myapp/db login=db_user password=db_password
  vault kv put secret/database-connect-string database=postgres serverAddress=192.168.1.10:5487 username=valiyev password=mypass
  vault kv get secret/applications/myapp/db
  # create policy
  vault policy write pl-agent-app-test - << EOF
path "secret/data/applications/myapp/*" {
  capabilities = ["read"]
}
path "secret/metadata/applications/myapp/*" {
  capabilities = ["list"]
}

path "secret/data/database-connect-string" {
  capabilities = ["read"]
}

path "secret/metadata/database-connect-string" {
  capabilities = ["list"]
}
EOF
  # create role
  vault auth enable approle
  vault write -f auth/approle/role/agent-app-test policies="pl-agent-app-test"
  # read role-id and write to "./role-id"
  vault read auth/approle/role/agent-app-test/role-id
  # create secret-id. note secret "secret-id" and write to "./secret-id"
  vault write -f auth/approle/role/agent-app-test/secret-id
