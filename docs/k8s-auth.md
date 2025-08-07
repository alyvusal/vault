# Kubernetes Authentication with Vault

## Enable kubernetes authentication method

### Miniamal setup if vault installed in the same cluster

If you're running Vault inside the same Kubernetes cluster and it’s configured with the right service account that has `system:auth-delegator` permissions — it might be able to pick up some defaults internally (depending on how you deployed Vault, like via Helm chart).

```bash
# Enable Kubernetes authentication method in Vault
vault auth enable -path kubernetes kubernetes

# Configure the Kubernetes authentication method in Vault
vault write auth/kubernetes/config kubernetes_host="https://kubernetes.default.svc.cluster.local"

# Create sa with system:auth-delegator permissions
kubectl apply -f examples/auth/k8s/minimal.yaml
```

### Full setup if vault installed outside the cluster

```bash
# Enable Kubernetes authentication method in Vault
vault auth enable -path kubernetes kubernetes

# Create a service account and secret for it
kubectl apply -f examples/auth/k8s/full.yaml

# Extract Kubernetes Cluster Info for Vault Configuration
export SA_SECRET_NAME=$(kubectl get secrets --output=json | jq -r '.items[].metadata | select(.name|startswith("vault-sa-full-")).name')

export SA_JWT_TOKEN=$(kubectl exec vault-0 -n vault -- /bin/sh -c "cat /var/run/secrets/kubernetes.io/serviceaccount/token")
# export SA_JWT_TOKEN=$(kubectl get secret $SA_SECRET_NAME --output 'go-template={{ .data.token }}' | base64 --decode)

export SA_CA_CRT=$(kubectl exec vault-0 -n vault -- /bin/sh -c "cat /var/run/secrets/kubernetes.io/serviceaccount/ca.crt")
# export SA_CA_CRT=$(kubectl config view --raw --minify --flatten --output 'jsonpath={.clusters[].cluster.certificate-authority-data}' | base64 -d | awk '{printf "%s\\n", $0}')

# export K8S_HOST=$(kubectl config view --raw --minify --flatten --output 'jsonpath={.clusters[].cluster.server}')
export K8S_HOST="https://kubernetes.default.svc.cluster.local"

# Configure the Kubernetes authentication method in Vault
vault write auth/kubernetes/config \
     token_reviewer_jwt="$SA_JWT_TOKEN" \
     kubernetes_host="$K8S_HOST" \
     kubernetes_ca_cert="$SA_CA_CRT" \
     issuer="https://kubernetes.default.svc.cluster.local"

#  kubernetes_ca_cert=@/var/run/secrets/kubernetes.io/serviceaccount/ca.crt"
Vault CLI interprets this as:
Read the contents of /var/run/secrets/kubernetes.io/serviceaccount/ca.crt
Use its content as the value for the kubernetes_ca_cert parameter in the API request
```

## Apps

### Example 1: Direct API Calls (manually from shell CLI)

```bash
# Create a role that binds the Kubernetes service account to the Vault policy
vault write auth/kubernetes/role/webapp \
  bound_service_account_names=webapp bound_service_account_namespaces=default \
  policies=webapp ttl=24h

# enable secret engine and create secret in vault
vault secrets enable -path=secret kv-v2
vault kv put secret/webapp/config username="static-user" password="static-password"
vault kv get secret/webapp/config

# create a policy that allows reading the secret
vault policy write webapp - <<EOF
path "secret/data/webapp/config" {
  capabilities = ["read"]
}
EOF

# create app
kubectl apply -f examples/webapp.yaml

# verify if app can read secret
kubectl port-forward $(kubectl get pod -l app=webapp -o jsonpath="{.items[0].metadata.name}") 8080:8080
curl http://localhost:8080
  password:static-password username:static-user
```

Get secret over API

```bash
vault secrets enable -path=secret kv-v2
vault kv put secret/tls/apitest username="apiuser" password="supersecret"
vault kv get secret/tls/apitest

$ curl -s -k --cacert $WORKDIR/vault.ca --header "X-Vault-Token: $CLUSTER_ROOT_TOKEN" $VAULT_ADDR/v1/secret/data/tls/apitest | jq .data.data
{
  "password": "supersecret",
  "username": "apiuser"
}
```

### Example 2: Direct API Calls (from within application code)

```bash
# Enables the KV (Key-Value) v2 secrets engine at the path secret/
vault secrets enable -path=secret kv-v2

# Defines a Vault read-only policy (myapp-kv-ro) that allows reading and listing secrets under secret/data/myapp/*.
vault policy write myapp-kv-ro - <<EOF
path "secret/data/myapp/*" {
    capabilities = ["read", "list"]
}
EOF

# Creates a Vault service account (vault-auth) with the myapp-kv-ro policy.
vault kv put secret/myapp/config \
      username='appuser' \
      password='suP3rsec(et!' \
      ttl='30s'

# Create a Vault role that binds the Kubernetes service account to the Vault policy
# This role allows the service account to authenticate with Vault and access the secrets defined in the myapp-kv-ro policy.
# The role is named "example" and it binds to the vault-auth service account in the default namespace.
# The role has a time-to-live (TTL) of 24 hours.
vault write auth/kubernetes/role/devwebapp \
     bound_service_account_names=devwebapp \
     bound_service_account_namespaces=default \
     token_policies=myapp-kv-ro \
     ttl=24h

# create app
kubectl apply -f examples/devwebapp.yaml

# exec into pod
kubectl exec --stdin=true --tty=true devwebapp -- /bin/sh
# generate token for vault-auth-2 sa
KUBE_TOKEN=$(cat /var/run/secrets/kubernetes.io/serviceaccount/token)
VAULT_ADDR=http://vault.vault:8200
# see which roles atatched to it
curl -s -k --request POST --data '{"jwt": "'"$KUBE_TOKEN"'", "role": "devwebapp"}' $VAULT_ADDR/v1/auth/kubernetes/login | python3 -m json.tool
```

### Example 3: Explicit Sidecar injection

```bash
# Enables the KV (Key-Value) v2 secrets engine at the path secret/
vault secrets enable -path=secret kv-v2

# Defines a Vault read-only policy (myapp-kv-ro) that allows reading and listing secrets under secret/data/myapp/*.
vault policy write myapp-kv-ro - <<EOF
path "secret/data/myapp/*" {
    capabilities = ["read", "list"]
}
EOF

# Creates a Vault service account (vault-auth) with the myapp-kv-ro policy.
vault kv put secret/myapp/config \
      username='appuser' \
      password='suP3rsec(et!' \
      ttl='30s'

# Create a Vault role that binds the Kubernetes service account to the Vault policy
# This role allows the service account to authenticate with Vault and access the secrets defined in the myapp-kv-ro policy.
# The role is named "example" and it binds to the vault-auth service account in the default namespace.
# The role has a time-to-live (TTL) of 24 hours.
vault write auth/kubernetes/role/nginx \
     bound_service_account_names=nginx-auto-auth \
     bound_service_account_namespaces=default \
     token_policies=myapp-kv-ro \
     ttl=24h

# create app
kubectl apply -f examples/nginx-auto-auth.yaml

# open shell into pod
curl localhost
...
<li><pre>username: appuser</pre></li>
<li><pre>password: suP3rsec(et!</pre></li>
...
```

### Example 4: [Agent sidecar inject with annotation](https://developer.hashicorp.com/vault/docs/deploy/kubernetes/injector)

- [Annotations](https://developer.hashicorp.com/vault/docs/deploy/kubernetes/injector/annotations)

```bash
# enable secret engine
vault secrets enable -version=2 kv

# create secret
vault kv put kv/api APP_SECRET=my_secure_secret

# create policy
vault policy write app - <<EOF
path "kv/data/api*" {
  capabilities = ["read"]
}
EOF

vault write auth/kubernetes/role/api \
   bound_service_account_names=api-serviceaccount \
   bound_service_account_namespaces=default \
   policies=app \
   ttl=1h

# create app
kubectl apply -f examples/api-agent-inject.yaml

# open shell into pod
curl http://localhost:8080
```

### Example 5: [vault-secrets-operator](https://developer.hashicorp.com/vault/docs/deploy/kubernetes/vso)

The Vault Secrets Operator (VSO) allows Pods to consume Vault secrets and HCP Vault Secrets Apps natively from Kubernetes Secrets.

[CRDS](https://developer.hashicorp.com/vault/docs/deploy/kubernetes/vso/sources/vault#vault-secret-custom-resource-definitions):

- `VaultAuthGlobal`: Namespaced resource that provides shared Vault authentication configuration that can be inherited by multiple `VaultAuth` custom resources.
- `VaultAuth`: Provide the configuration necessary for the Operator to authenticate to a single Vault server instance as specified in a `VaultConnection` custom resource.
- `VaultConnection`: Vault connection details
- `VaultStaticSecret`: Provides the configuration necessary for the Operator to synchronize a single Vault static Secret to a single Kubernetes Secret.
- `VaultPKISecret`: Provides the configuration necessary for the Operator to synchronize a single Vault PKI Secret to a single Kubernetes Secret.
- `VaultDynamicSecret`: Provides the configuration necessary for the Operator to synchronize a single Vault dynamic Secret to a single Kubernetes Secret.

create secret in vault for test

```bash
# Create a role that binds the Kubernetes service account to the Vault policy
vault write auth/kubernetes/role/webapp \
  bound_service_account_names=webapp bound_service_account_namespaces=default \
  policies=webapp ttl=24h

# enable secret engine and create secret in vault
vault secrets enable -path=secret kv-v2
vault kv put secret/webapp/config username="static-user" password="static-password"
vault kv get secret/webapp/config

# create a policy that allows reading the secret
vault policy write webapp - <<EOF
path "secret/data/webapp/config" {
  capabilities = ["read"]
}
EOF
```

install vault-secrets-operator and get secret from vault

```bash
# Install
helm repo add hashicorp https://helm.releases.hashicorp.com

helm upgrade --install vault-secrets-operator hashicorp/vault-secrets-operator \
  --namespace vault --create-namespace \
  --version 0.10.0

# Create a Vault connection details
kubectl apply -f examples/vault-secrets-operator/VaultConnection.yaml

# authenticate with Vault
kubectl apply -f examples/vault-secrets-operator/VaultAuth.yaml

# Read secret from Vault and create a Kubernetes Secret
kubectl apply -f examples/vault-secrets-operator/VaultStaticSecret.yaml

# Verify secret
kubectl get secret webapp-static-secret-v2 -o yaml
kubectl describe VaultStaticSecret webapp-static-secret-v1
kubectl describe VaultStaticSecret webapp-static-secret-v2
```
