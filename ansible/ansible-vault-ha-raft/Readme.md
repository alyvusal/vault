# Readme

[TODO]

- Add autounseal script to transit vm. crontab: @reboot sleep 30 && /home/vagrant/unseal.sh
- write seal and root keys of vault and transit servers to both servers in kv-2
- remove duplicate configuration from ansible playbooks, make more clear and readable

## Ansible version

```shell
[admin@local ~]$ ansible --version
ansible 2.9.16
  config file = /etc/ansible/ansible.cfg
  configured module search path = ['/home/admin/.ansible/plugins/modules', '/usr/share/ansible/plugins/modules']
  ansible python module location = /usr/lib/python3.6/site-packages/ansible
  executable location = /usr/bin/ansible
  python version = 3.6.8 (default, Aug 24 2020, 17:57:11) [GCC 8.3.1 20191121 (Red Hat 8.3.1-5)]
```

## Vault version

```shell
[admin@local ~]$ vault version
Vault v1.6.1 (6d2db3f033e02e70202bef9ec896360062b88b03)
```

## Server info

- Server count: 4
- OS: CentOS 8.3

```shell
[admin@local ~]$ cat /etc/system-release
CentOS Linux release 8.3.2011
```

- user: sudo user

```shell
[admin@local ~]$ ssh-copy-id <server_ip>
```

- Vault4 server will be used for auto unseal transit engine

## Usage

Get repo

```shell
[admin@local ~]$ git clone ... 
[admin@local ~]$ cd ...
```

See script parameters:

```shell
[admin@local ~]$ ./setup.sh
```

Edit hosts file per your need

```shell
[admin@local ~]$ ./setup.sh edit
```

Deploy Vault server:

```shell
[admin@local ~]$ vagrant up
[admin@local ~]$ ./setup apply
```

## Folder tree

```shell
[admin@local ~]$ tree
.
├── cleanup.yml
├── deploy.yml
├── extra
│   ├── prometheus-vault-config.yml
│   └── Readme.md
├── files
│   ├── cert_gen.sh
│   ├── tls.crt
│   ├── tls.key
│   ├── vault.crt
│   └── vault.key
├── hosts
├── include_tasks
│   ├── chronyd.yml
│   ├── cluster.yml
│   ├── hardening.yml
│   ├── initvault.yml
│   ├── installvault.yml
│   ├── joinnodes.yml
│   ├── setupvault.yml
│   ├── test.yml
│   └── transitengine.yml
├── Readme.md
├── setup.sh
├── templates
│   ├── chrony_conf.j2
│   ├── vault-consuldb.hcl.j2
│   ├── vault-inmem.hcl.j2
│   ├── vault-rafdb.hcl.j2
│   └── vault.service.original.j2
├── vars
│   └── variables.yml
└── vaultpass

5 directories, 28 files
```

## [TODO]

add vagrant file to this folder
