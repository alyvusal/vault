# Vault server

Vault operates as a client/server application. The Vault server is the only piece of the Vault architecture that interacts with the data storage and backends. All operations done via the Vault CLI interact with the server over a TLS connection.

## Installation

[download and unzip binary](https://learn.hashicorp.com/vault/getting-started/install) to `/usr/local/bin/` directory and [enable auto complete](https://learn.hashicorp.com/vault/getting-started/advanced-shell-configuration) with:

```shell
export VAULT_VERSION="1.4.2"
export VAULT_URL="https://releases.hashicorp.com/vault" \

curl --silent --remote-name \
     "${VAULT_URL}/${VAULT_VERSION}/vault_${VAULT_VERSION}_linux_amd64.zip"

curl --silent --remote-name \
      "${VAULT_URL}/vault/${VAULT_VERSION}/vault_${VAULT_VERSION}_SHA256SUMS"

curl --silent --remote-name \
      "${VAULT_URL}/${VAULT_VERSION}/${VAULT_VERSION}/vault_${VAULT_VERSION}_SHA256SUMS.sig"

sudo mv vault /usr/local/bin/
vault -autocomplete-install
source ~/.bashrc
```

### enable audit, logs into container console

vault audit enable file file_path=stdout

---

### Dev Mode

You can start Enable [development mode](https://learn.hashicorp.com/vault/getting-started/dev-server). In this mode, Vault runs in-memory and starts unsealed. This for testing purposes.

```shell
vault server -dev
```

Now you can open http://127.0.0.1:8200 or use CLI

```shell
export VAULT_ADDR='http://127.0.0.1:8200'
echo "qb2uVVZ2r4N+2GO3LLQ7lgKb2FlePcmqw/6PDQ0y/yA=" > unseal.key
export VAULT_ROOT_TOKEN_ID="s.I2IeAnDQI4jrpmZc7aJ9c6hZ"
vault status
```

---

Give Vault the ability to use the mlock syscall without running the process as root. The mlock syscall prevents memory from being swapped to disk.  
`sudo setcap cap_ipc_lock=+ep /usr/local/bin/vault`

Create a unique, non-privileged system user to run Vault.  
`sudo useradd --system --home /etc/vault.d --shell /bin/false vault` or
`sudo useradd -r -d /etc/vault.d -s /bin/false vault`

## Prepare for systemd

[Deployment Guide](https://learn.hashicorp.com/vault/operations/ops-deployment-guide)

```shell
sudo mkdir -p /opt/vault
sudo chown -R vault:vault /opt/vault
sudo tee /etc/systemd/system/vault.service <<EOF
[Unit]
Description="HashiCorp Vault - A tool for managing secrets"
Documentation=https://www.vaultproject.io/docs/
Requires=network-online.target
After=network-online.target
ConditionFileNotEmpty=/etc/vault.d/vault.hcl
StartLimitIntervalSec=60
StartLimitBurst=3

[Service]
User=vault
Group=vault
ProtectSystem=full
ProtectHome=read-only
PrivateTmp=yes
PrivateDevices=yes
SecureBits=keep-caps
AmbientCapabilities=CAP_IPC_LOCK
Capabilities=CAP_IPC_LOCK+ep
CapabilityBoundingSet=CAP_SYSLOG CAP_IPC_LOCK
NoNewPrivileges=yes
ExecStart=/usr/local/bin/vault server -config=/etc/vault.d/vault.hcl
ExecReload=/bin/kill --signal HUP $MAINPID
KillMode=process
KillSignal=SIGINT
Restart=on-failure
RestartSec=5
TimeoutStopSec=30
StartLimitInterval=60
StartLimitIntervalSec=60
StartLimitBurst=3
LimitNOFILE=65536
LimitMEMLOCK=infinity

[Install]
WantedBy=multi-user.target
EOF
```

## Helm

```shell
helm repo add hashicorp https://helm.releases.hashicorp.com
helm install vault hashicorp/vault --set ui.enabled=true --set ui.serviceType=LoadBalancer --set server.ha.enabled=true -f values.yml
```

```shell
# List the available releases
$ helm search repo hashicorp/vault -l
NAME            CHART VERSION   APP VERSION DESCRIPTION
hashicorp/vault 0.5.0                       Install and configure Vault on Kubernetes.
hashicorp/vault 0.4.0                       Install and configure Vault on Kubernetes.
```

Create acl policy on consul server

https://www.vaultproject.io/docs/configuration/storage/consul

consul > ACL > Policies: create following policy:

```json
{
  "key_prefix": {
    "vault/": {
      "policy": "write"
    }
  },
  "node_prefix": {
    "": {
      "policy": "write"
    }
  },
  "service": {
    "vault": {
      "policy": "write"
    }
  },
  "agent_prefix": {
    "": {
      "policy": "write"
    }
  },
  "session_prefix": {
    "": {
      "policy": "write"
    }
  }
}
```

based on above policy create token on ACL tab, then copy token from there to values.yml

```shell
helm install vault hashicorp/vault -f vault-values.yml
```

open GUI from service ip and unseal 

**or from command line**  

```shell
kubectl exec -ti vault-0 -- vault operator init
kubectl exec -ti vault-0 -- vault operator unseal
```

check which pod is in running state:

```shell
kubectl get pods
```

for other not READY pods (whcih show 0/1) do:

```shell
kubectl exec -it vault-1 -- vault operator unseal
kubectl exec -it vault-2 -- vault operator unseal
```

kubectl exec -ti vault-0 -- vault status
kubectl exec -ti vault-1 -- vault status
kubectl exec -ti vault-2 -- vault status

## Raft (built-in storage)

https://www.vaultproject.io/docs/platform/k8s/helm/examples/ha-with-raft

```shell
helm install vault hashicorp/vault \
  --set='server.ha.enabled=true' \
  --set='server.ha.raft.enabled=true'
```

Next, initialize and unseal vault-0 pod:

```shell
kubectl exec -ti vault-0 -- vault operator init
kubectl exec -ti vault-0 -- vault operator unseal
```

Finally, join the remaining pods to the Raft cluster and unseal them. The pods will need to communicate directly so we'll configure the pods to use the internal service provided by the Helm chart:

```shell
kubectl exec -ti vault-1 -- vault operator raft join http://vault-0.vault-internal:8200
kubectl exec -ti vault-1 -- vault operator unseal

kubectl exec -ti vault-2 -- vault operator raft join http://vault-0.vault-internal:8200
kubectl exec -ti vault-2 -- vault operator unseal
```

To verify if the Raft cluster has successfully been initialized, run the following.
First, login using the root token on the vault-0 pod:
Next, list all the raft peers:

```shell
kubectl exec -ti vault-0 -- vault login
kubectl exec -ti vault-0 -- vault operator raft list-peers
```

### Example pod 

The flow of the workshop is outlined below:

- Prepare a Kubernetes cluster of your choice.
- Deploy Consul as a backend for Vault.
- Set up self-signed certificates for Vault communication.
- Deploy Vault.
- Set up ACLs for Vault.
- Set up the Kubernetes Vault authentication method.
- Deploy an application that retrieves the secret from Vault.

- https://medium.com/hashicorp-engineering/hashicorp-vault-delivering-secrets-with-kubernetes-1b358c03b2a3
- https://quarkus.io/guides/vault-auth
- https://github.com/hashicorp/hands-on-with-vault-on-kubernetes

`kubectl create serviceaccount vault-auth`

vault-auth-service-account.yaml

```yml
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: vault-auth
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: role-tokenreview-binding
  namespace: default
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:auth-delegator
subjects:
- kind: ServiceAccount
  name: vault-auth
  namespace: default
```

kubectl apply -f vault-auth-service-account.yaml

creat ekubernetes authentication in vault 

```shell
# Set VAULT_SA_NAME to the service account you created earlier
export VAULT_SA_NAME=$(kubectl get sa vault-auth -o jsonpath="{.secrets[*]['name']}")
# Set SA_JWT_TOKEN value to the service account JWT used to access the TokenReview API
export SA_JWT_TOKEN=$(kubectl get secret $VAULT_SA_NAME -o jsonpath="{.data.token}" | base64 --decode; echo)
# Set SA_CA_CRT to the PEM encoded CA cert used to talk to Kubernetes API
export SA_CA_CRT=$(kubectl get secret $VAULT_SA_NAME -o jsonpath="{.data['ca\.crt']}" | base64 --decode; echo)

echo $SA_JWT_TOKEN
echo
echo $SA_CA_CRT
```
kubectl appy -f https://raw.githubusercontent.com/Andrew-Klaas/hashi-k8s-demo/master/demo/application_deploy_sidecar/python_deploy.yaml

### Automatic backup

https://medium.com/hashicorp-engineering/how-to-backup-a-hashicorp-vault-integrated-storage-cluster-with-minio-33b88399bf63

### Test load

```shell
ab -n4000 -c4000 -H "X-Vault-Token: ******" https://example.com/v1/kv/data/stage/test
```

## REFERENCE

> - Hardening: https://learn.hashicorp.com/vault/day-one/production-hardening
> https://techsquad.rocks/blog/getting_started_with_hashicorp_vault_on_kubernetes/
> https://www.vaultproject.io/docs/platform/k8s/helm/run
> [Issue on Kubernetes](https://learn.hashicorp.com/vault/kubernetes/k8s-security-concerns)
https://learn.hashicorp.com/vault/new-release/inspecting-data-integrated-storage
> https://kubevault.com/docs/v0.3.0/setup/
> https://www.vaultproject.io/docs/platform/k8s/helm/run#protecting-sensitive-vault-configurations
> https://learn.hashicorp.com/vault/identity-access-management/vault-agent-k8s
> https://www.bogotobogo.com/DevOps/Docker/Docker_Kubernetes_Vault_Consul_minikube.php
> https://deepsource.io/blog/setup-vault-kubernetes/
> https://learn.hashicorp.com/vault/new-release/raft-storage
> https://learn.hashicorp.com/vault/security/iam-policies
> https://learn.hashicorp.com/vault/identity-access-management/iam-policies
> https://docs.armory.io/docs/spinnaker-install-admin-guides/secrets/vault-k8s-configuration/
> https://coreos.com/tectonic/docs/latest/vault-operator/user/kubernetes-auth-backend.html
> https://itnext.io/effective-secrets-with-vault-and-kubernetes-9af5f5c04d06
