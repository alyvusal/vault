# Installation

## [helm](https://developer.hashicorp.com/vault/docs/deploy/kubernetes/helm)

```bash
# Create a working directory
# This directory will be used to store temporary files and certificates
export WORKDIR=$(mktemp -d)

# Add chart
helm repo add hashicorp https://helm.releases.hashicorp.com
```

### TLS enabled (https)

#### Prepare certificate

Generate SSL

```bash
export VAULT_K8S_NAMESPACE="vault"
export VAULT_HELM_RELEASE_NAME="vault"
export VAULT_SERVICE_NAME="vault-internal"
export K8S_CLUSTER_NAME="cluster.local"

# Generate the private key
openssl genrsa -out ${WORKDIR}/vault.key 2048

# Create the CSR configuration file
cat > ${WORKDIR}/vault-csr.conf <<EOF
[req]
default_bits = 2048
prompt = no
encrypt_key = yes
default_md = sha256
distinguished_name = kubelet_serving
req_extensions = v3_req
[ kubelet_serving ]
O = system:nodes
CN = system:node:*.${VAULT_K8S_NAMESPACE}.svc.${K8S_CLUSTER_NAME}
[ v3_req ]
basicConstraints = CA:FALSE
keyUsage = nonRepudiation, digitalSignature, keyEncipherment, dataEncipherment
extendedKeyUsage = serverAuth, clientAuth
subjectAltName = @alt_names
[alt_names]
DNS.1 = ${VAULT_SERVICE_NAME}
DNS.2 = ${VAULT_SERVICE_NAME}.${VAULT_K8S_NAMESPACE}.svc.${K8S_CLUSTER_NAME}
DNS.3 = ${VAULT_K8S_NAMESPACE}
IP.1 = 127.0.0.1
EOF

# Generate the CSR
openssl req -new -key ${WORKDIR}/vault.key -out ${WORKDIR}/vault.csr -config ${WORKDIR}/vault-csr.conf

# Issue the Certificate
cat > ${WORKDIR}/csr.yaml <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
   name: vault.svc
spec:
   signerName: kubernetes.io/kubelet-serving
   expirationSeconds: 8640000
   request: $(cat ${WORKDIR}/vault.csr|base64|tr -d '\n')
   usages:
   - digital signature
   - key encipherment
   - server auth
EOF
kubectl create -f ${WORKDIR}/csr.yaml
kubectl get certificatesigningrequests.certificates.k8s.io

kubectl certificate approve vault.svc
kubectl get csr vault.svc

# Retrieve the certificate
kubectl get csr vault.svc -o jsonpath='{.status.certificate}' | openssl base64 -d -A -out ${WORKDIR}/vault.crt

# Retrieve Kubernetes CA certificate
kubectl config view \
--raw \
--minify \
--flatten \
-o jsonpath='{.clusters[].cluster.certificate-authority-data}' \
| base64 -d > ${WORKDIR}/vault.ca

kubectl create namespace $VAULT_K8S_NAMESPACE

kubectl create secret generic vault-ha-tls \
  -n $VAULT_K8S_NAMESPACE \
  --from-file=vault.key=${WORKDIR}/vault.key \
  --from-file=vault.crt=${WORKDIR}/vault.crt \
  --from-file=vault.ca=${WORKDIR}/vault.ca
```

#### Deploy vault with TLS created above

```bash
helm upgrade -i vault hashicorp/vault \
  --create-namespace --namespace vault \
  --version 0.30.0 \
  -f k8s/helm/vault-kind-raft-tls.yaml

# if tls and consul used as storage
# kubectl --namespace vault create secret tls tls-server --cert ./tls-server.cert --key ./tls-server.key
# kubectl create secret generic consul-token --from-file=./consul_token
```

init cluster and unseal

```bash
$ kubectl exec -n $VAULT_K8S_NAMESPACE -it vault-1 -- /bin/sh
  vault operator raft join -address=https://vault-1.vault-internal:8200 -leader-ca-cert="$(cat /vault/userconfig/vault-ha-tls/vault.ca)" -leader-client-cert="$(cat /vault/userconfig/vault-ha-tls/vault.crt)" -leader-client-key="$(cat /vault/userconfig/vault-ha-tls/vault.key)" https://vault-0.vault-internal:8200

kubectl -n vault exec -ti vault-1 -- vault operator unseal $VAULT_UNSEAL_KEY

$ kubectl exec -n $VAULT_K8S_NAMESPACE -it vault-2 -- /bin/sh
  vault operator raft join -address=https://vault-2.vault-internal:8200 -leader-ca-cert="$(cat /vault/userconfig/vault-ha-tls/vault.ca)" -leader-client-cert="$(cat /vault/userconfig/vault-ha-tls/vault.crt)" -leader-client-key="$(cat /vault/userconfig/vault-ha-tls/vault.key)" https://vault-0.vault-internal:8200

kubectl -n vault exec -ti vault-1 -- vault operator unseal $VAULT_UNSEAL_KEY
```

### non-TLS (http)

#### Deploy vault without TLS

```bash
helm upgrade -i vault hashicorp/vault \
  --create-namespace --namespace vault \
  --version 0.30.0 \
  -f k8s/helm/vault-kind-raft.yaml
```

init and unseal vault

```bash
kubectl -n vault exec vault-0 -- vault operator init -key-shares=1 -key-threshold=1 -format=json | tee ${WORKDIR}/cluster-keys.json
VAULT_UNSEAL_KEY=$(jq -r ".unseal_keys_b64[]" ${WORKDIR}/cluster-keys.json)
kubectl -n vault exec vault-0 -- vault operator unseal $VAULT_UNSEAL_KEY

## join other nodes to cluster and unseal
for i in 1 2; do
  kubectl -n vault exec -ti vault-$i -- vault operator raft join http://vault-0.vault-internal:8200
  kubectl -n vault exec -ti vault-$i -- vault operator unseal $VAULT_UNSEAL_KEY
done
```

## Verify

```bash
export CLUSTER_ROOT_TOKEN=$(jq -r ".root_token" ${WORKDIR}/cluster-keys.json)

# non-TLS
export VAULT_ADDR=http://vault-192.168.0.100.nip.io
vault login $CLUSTER_ROOT_TOKEN

# TLS
export VAULT_ADDR=https://vault-192.168.0.100.nip.io
export VAULT_CACERT=${WORKDIR}/vault.ca
export VAULT_CLIENT_CERT=${WORKDIR}/vault.crt
export VAULT_CLIENT_KEY=${WORKDIR}/vault.key
vault login -tls-skip-verify $CLUSTER_ROOT_TOKEN
# or
export VAULT_SKIP_VERIFY=true
vault login $CLUSTER_ROOT_TOKEN
# or
vault login -ca-cert ${WORKDIR}/vault.ca -client-cert ${WORKDIR}/vault.crt \
  -client-key ${WORKDIR}/vault.key $CLUSTER_ROOT_TOKEN

vault operator raft list-peers
```
