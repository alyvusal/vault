#!/bin/bash

rm vault.* config.cnf ca.cnf ca.db.*

tee ca.cnf <<EOF
[ ca ]
default_ca = ca_default
[ ca_default ]
new_certs_dir = .
database = ca.db.index
serial = ca.db.serial
RANDFILE = ca.db.rand
certificate = tls.crt
private_key = tls.key
default_days = 365
default_crl_days = 30
default_md = md5
preserve = no
policy = generic_policy
copy_extensions = copy
[ generic_policy ]
countryName = optional
stateOrProvinceName = optional
localityName = optional
organizationName = optional
organizationalUnitName = optional
commonName = optional
emailAddress = optional
EOF

touch ca.db.index
echo "1234" > ca.db.serial

tee config.cnf <<EOF
[req]
default_bits = 4096
prompt = no
default_md = sha256
req_extensions = req_ext
distinguished_name = dn
[ dn ]
CN=vault
[ req_ext ]
subjectAltName = @alt_names
[ alt_names ]
DNS.1 = vault1
DNS.2 = vault2
DNS.3 = vault3
DNS.4 = vault4
IP.1 = 192.168.33.41
IP.2 = 192.168.33.42
IP.3 = 192.168.33.43
IP.4 = 192.168.33.44
EOF

openssl req -new -keyout vault.key -out vault.csr -outform PEM -nodes -config config.cnf
openssl req -text -noout -in vault.csr
openssl ca -batch -config ca.cnf -out vault.crt -infiles vault.csr
openssl x509 -noout -text -in vault.crt
