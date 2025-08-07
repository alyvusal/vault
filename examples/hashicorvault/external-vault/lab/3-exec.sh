kubectl exec \
    $(kubectl get pod --selector='app=devwebapp' --output='jsonpath={.items[0].metadata.name}') \
    -- curl -s localhost:8080 ; echo
