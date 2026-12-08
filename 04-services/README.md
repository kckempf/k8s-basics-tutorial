# 04 Services

Pods come and go, and each one gets a new IP address. A Service gives a set of
Pods one stable name and address, and spreads requests across the Pods that
match its selector **and are ready**.

Needs: the `web` Deployment from step 2.

## Run it

```bash
kubectl apply -f 04-services/service.yaml
kubectl get service web
kubectl get endpointslices -l kubernetes.io/service-name=web
```

The EndpointSlice lists the Pod IPs behind the Service. It's kept up to date by
yet another controller.

## Call it from inside the cluster

Start a throwaway client Pod with a shell:

```bash
kubectl run client --rm -it --image=busybox:1.37 --restart=Never -- sh
```

Then, inside it:

```sh
for i in 1 2 3 4 5 6; do wget -qO- http://web; done
```

Different Pods answer. `web` resolves through cluster DNS. The full name is
`web.default.svc.cluster.local`. Type `exit` to leave (the Pod deletes itself).

## Readiness: only ready Pods get traffic

Each `web` Pod has a readiness probe that checks `/ready` every 2 seconds.
Make one Pod fail it:

```bash
kubectl exec <one-of-the-web-pods> -- rm /www/ready
kubectl get pods                         # READY shows 0/1, but STATUS is still Running
kubectl get endpointslices -l kubernetes.io/service-name=web -o yaml | grep -A2 conditions
```

The Pod is running but receives no traffic. Repeat the `wget` loop from the
client Pod: that Pod's name never appears. This is why a rollout can look
"running" and still not serve: Running means the process started, Ready means
it's fit for traffic.

Put it back:

```bash
kubectl exec <same-pod> -- touch /www/ready
```

## Try this

- Reach the Service from your laptop: `kubectl port-forward service/web 8080:80`.
- Change the Service's selector to `app: nope` and apply. The endpoints empty
  out and requests fail. A typo in a selector looks exactly like this.
