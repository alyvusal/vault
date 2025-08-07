kubectl exec -it     $(kubectl get pod --selector='app=devwebapp' --output='jsonpath={.items[0].metadata.name}')     -c app -- cat /vault/secrets/credentials.txt; echo
