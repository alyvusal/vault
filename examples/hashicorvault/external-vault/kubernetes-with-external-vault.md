# Kubernetes with external vault

## Vault side

create test user and password in kv-2

```shell
vault kv put secret/devwebapp/config username=user1 password=pass1
```

Policites > create policy
  Name: internal-app

```hcl
path "secret/data/devwebapp/config" {
  capabilities = ["read"]
}
```

### Enable kubernetes auth method

#### GUI

Access > Auth Methods > Enable Kubernetes
Kubernetes Auth > Roles > 
  Name: internal-app
  Policy: internal-app

#### Command line

```shell
VAULT_HELM_SECRET_NAME="internal-app-token-nbjfn"
SA_JWT_TOKEN=$(kubectl get secret $VAULT_HELM_SECRET_NAME --output='go-template={{ .data.token }}' | base64 --decode)
KUBE_CA_CERT=$(kubectl config view --raw --minify --flatten --output='jsonpath={.clusters[].cluster.certificate-authority-data}' | base64 --decode)
KUBE_HOST=$(kubectl config view --raw --minify --flatten --output='jsonpath={.clusters[].cluster.server}')

vault auth enable kubernetes

vault write auth/kubernetes/config \
  token_reviewer_jwt="$SA_JWT_TOKEN" \
  kubernetes_host="$KUBE_HOST" \
  kubernetes_ca_cert="$KUBE_CA_CERT"

vault write auth/kubernetes/role/internal-app \
    bound_service_account_names=internal-app \
    bound_service_account_namespaces=default \
    policies=internal-app \
    ttl=24h
```
 
## Kubernetes side

### Install vault helm chart with external vault specified

```shell
helm install vault hashicorp/vault   --set "injector.externalVaultAddr=http://192.168.33.1:8200"
```

### Inject secrets into the pod

```shell
$ cat patch-02-inject-secrets.yml
spec:
  template:
    metadata:
      annotations:
        vault.hashicorp.com/agent-inject: "true"
        vault.hashicorp.com/role: "devweb-app"
        vault.hashicorp.com/agent-inject-secret-credentials.txt: "secret/data/devwebapp/config"
        vault.hashicorp.com/agent-inject-template-secret-credentials.txt: |
          {{- with secret "secret/helloworld" -}}
          postgresql://{{ .Data.data.username }}:{{ .Data.data.password }}@postgres:5432/wizard
          {{- end }}
        vault.hashicorp.com/role: "myapp"

$ kubectl patch deployment devwebapp --patch "$(cat patch-02-inject-secrets.yml)"
```

