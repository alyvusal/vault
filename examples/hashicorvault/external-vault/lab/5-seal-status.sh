kubectl exec \
    $(kubectl get pod --selector='app=devwebapp' --output='jsonpath={.items[0].metadata.name}') \
    -- curl -s http://external-vault:8200/v1/sys/seal-status | jq
