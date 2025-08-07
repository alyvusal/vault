#!/bin/bash
# @reboot sleep 10 && /home/vagrant/unseal.sh
file=/home/vagrant/unsealkeys
n=1

for f in $(ls output/transit/unseal_keys); do
  cat output/transit/unseal_keys/$f >> $file
  echo "" >> $file
done

while IFS= read -r line; do
  echo "#### Using key $n ####"
  let n+=1
  vault operator unseal "$line"
done < "$file"

