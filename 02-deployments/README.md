# 02 Deployments and the controller loop

A Deployment says "I want three of these Pods". The Deployment controller
compares that with what's actually running and fixes any difference, over and
over. You don't manage the Pods any more. You manage the description.

Keep `kubectl get pods -w` running in a second terminal for this step.

## Run it

```bash
kubectl apply -f 02-deployments/deployment.yaml
kubectl get deployments,replicasets,pods
```

There are three layers: the **Deployment** you wrote, a **ReplicaSet** it
created, and the **Pods** the ReplicaSet created. Pod names are the ReplicaSet's
name plus a random suffix.

Ignore the `readinessProbe` in the manifest for now. Step 4 explains it.

## Watch it heal

Delete one Pod (copy a name from `kubectl get pods`):

```bash
kubectl delete pod <one-of-the-web-pods>
```

In your watch terminal, a new Pod appears within seconds. You asked for three,
so the controller made it three again.

## Scale

```bash
kubectl scale deployment web --replicas=5
kubectl scale deployment web --replicas=3
```

## Roll out a change, then roll it back

Changing anything in the Pod template triggers a rolling update: new Pods come
up before old ones go away.

```bash
kubectl set env deployment/web VERSION=v2
kubectl rollout status deployment/web
kubectl get replicasets                   # a new ReplicaSet; the old one scaled to 0
kubectl exec deploy/web -- wget -qO- localhost:8080   # → ... (version v2)

kubectl rollout history deployment/web
kubectl rollout undo deployment/web       # back to v1, the old ReplicaSet scales up again
```

`rollout undo` prints a warning about `last-applied-configuration`. It's
harmless here: it means the cluster now differs from what you last applied. In
real work you'd roll back by applying the previous YAML from git instead.

## Try this

- Set `replicas: 4` in the YAML and `kubectl apply` it. Then run
  `kubectl scale --replicas=2`. Which one wins? (The last one written. The YAML
  file isn't the source of truth, the cluster is.)
- Roll out a broken image: `kubectl set image deployment/web web=busybox:does-not-exist`.
  Watch the rollout stall while the old Pods keep serving. Undo it.

Leave the `web` Deployment running. The next steps use it.
