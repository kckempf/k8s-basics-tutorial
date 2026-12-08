# 01 Pods

A Pod is the smallest thing Kubernetes runs: one or more containers sharing a
network address. This one runs a tiny web server that replies with its own name.

## Run it

```bash
kubectl apply -f 01-pods/pod.yaml
kubectl get pods
```

Wait until `STATUS` is `Running` and `READY` is `1/1`.

## Look inside

```bash
kubectl describe pod hello            # events at the bottom show what happened
kubectl exec -it hello -- sh          # a shell inside the container
  wget -qO- localhost:8080            # → Hello from hello
  exit
```

Reach it from your laptop with a port-forward (leave it running, open
http://localhost:8080 in a browser, then press Ctrl-C):

```bash
kubectl port-forward pod/hello 8080:8080
```

## Delete it

```bash
kubectl delete pod hello
kubectl get pods
```

It's gone, and nothing brings it back. Nothing was watching it. That's the
problem the next step solves.

## Try this

- Change the greeting in `pod.yaml` and `kubectl apply` again. Most fields of a
  running Pod can't be changed, so read the error. To change a Pod you replace it.
- Run `kubectl get pod hello -o yaml` and compare it to `pod.yaml`. Everything
  under `status:` was filled in by the cluster.
