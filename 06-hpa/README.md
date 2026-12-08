# 06 Horizontal Pod Autoscaler

The HPA is a controller that edits a Deployment's `replicas` for you. Every 15
seconds it compares the Pods' average CPU use with a target and scales up or down
to get closer to it.

Two things must be in place first:

- **metrics-server**, which collects CPU usage from each node. Without it the HPA
  has nothing to read.
- **CPU requests** on the Pods. The HPA measures usage as a percentage of the
  request: 50m used against a 100m request is 50%. Without a request there's
  nothing to divide by.

## Set it up

```bash
minikube addons enable metrics-server
kubectl apply -f 06-hpa/cpu-burner.yaml -f 06-hpa/hpa.yaml
kubectl get hpa cpu-burner -w
```

**`TARGETS` shows `<unknown>/50%` for the first minute or two. That's normal.**
metrics-server needs a little time to collect its first readings. Wait until it
shows a number like `cpu: 0%/50%`. If it still says `<unknown>` after 3 minutes,
check `kubectl top pods`. If that fails too, metrics-server isn't ready yet.

## Add load

In another terminal:

```bash
kubectl apply -f 06-hpa/load-generator.yaml
```

The load generator calls `cpu-burner` in a loop, and each call spends CPU.
Within a minute or two, watch `TARGETS` climb well above 50% and `REPLICAS` go
up. `kubectl get pods -w` shows the new Pods arriving.

## Remove load

```bash
kubectl delete -f 06-hpa/load-generator.yaml
```

CPU drops almost at once, but **replicas stay up for about 5 minutes.** That's
deliberate: the HPA waits for a stable 5-minute window before scaling down, so a
short lull doesn't cause the replicas to flap. Then it scales back to 1.

## Try this

- Remove the `resources:` block from `cpu-burner.yaml` and apply. `TARGETS`
  goes back to `<unknown>` for good, and `kubectl describe hpa cpu-burner`
  says why.
- Run `kubectl scale deployment cpu-burner --replicas=4` while the HPA is
  active. It's undone at the next check: the HPA owns `replicas` now.
- Look at `kubectl describe hpa cpu-burner`. The events show every scaling
  decision and the reason for it.

## Clean up everything

```bash
kubectl delete --ignore-not-found -f 06-hpa/ -f 05-ingress/ -f 04-services/ -f 02-deployments/
helm uninstall traefik -n traefik --kube-context minikube
```
