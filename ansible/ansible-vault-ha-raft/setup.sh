#! /bin/bash

case "${1}" in
  apply) ansible-playbook -i hosts deploy.yml --vault-password-file vaultpass ;;
  reapply)
    ansible-playbook -i hosts cleanup.yml --vault-password-file vaultpass && \
    ansible-playbook -i hosts deploy.yml --vault-password-file vaultpass
  ;;
  hosts) ansible-vault edit --vault-password-file vaultpass hosts ;;
  check) ansible-playbook -i hosts deploy.yml --vault-password-file vaultpass --syntax-check;;
  dry-run) ansible-playbook -i hosts deploy.yml --vault-password-file vaultpass -C;;
  cleanup) ansible-playbook -i hosts cleanup.yml --vault-password-file vaultpass;;
  tags)
  if [ "$2" == "" ]; then
  echo -e "You can use tags with following way:
  ansible-playbook -i hosts deploy.yml --vault-password-file vaultpass <tags>\n- Tags - "
  grep tags deploy.yml | grep -E "tags: [a-z]" | grep -v "#" | tr -d " " | cut -d: -f 2
  else ansible-playbook -i hosts deploy.yml --vault-password-file vaultpass -t "$2"
  fi
  ;;
  *) echo -e "
  ./setup.sh <parameter>

  Parameters:
        \e[32mapply\e[0m   : apply deploy.yml
        \e[32mreapply\e[0m : clean and reapply deploy.yml
        \e[32mhosts\e[0m   : edit hosts file
        \e[32mcheck\e[0m   : check yml syntax
        \e[32mdry-run\e[0m : see what will be changed before apply
        \e[32mcleanup\e[0m : cleanup deployment
        \e[32mtags\e[0m    : list tags
        "
  ;;
esac
