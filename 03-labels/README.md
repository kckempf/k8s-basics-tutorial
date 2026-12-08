# 03 Labels and selectors

Labels are key/value tags on any object. Selectors are queries over them. They
are how Kubernetes objects find each other: the Deployment from step 2 doesn't
keep a list of its Pods, it counts the Pods that match `app=web`.

Needs: the `web` Deployment from step 2.

## Query by label

```bash
kubectl get pods --show-labels
kubectl get pods -l app=web
kubectl get pods -l 'app in (web, hello)'
```

## Take a Pod away from its Deployment

Pick one `web` Pod and change its label:

```bash
kubectl label pod <one-of-the-web-pods> app=debug --overwrite
kubectl get pods --show-labels
```

Now there are four Pods. The relabelled one no longer matches `app=web`, so the
controller only counted two and created a third. The old Pod keeps running, but
nothing manages it any more.

This is a real debugging trick: pull a misbehaving Pod out of rotation and
inspect it while the Deployment replaces it.

Clean up:

```bash
kubectl delete pod -l app=debug
```

## Try this

- Add your own label to a Pod (`kubectl label pod <name> owner=me`) and select on
  it. Extra labels don't affect ownership, only the ones in the selector do.
- Look at `kubectl get pod <name> -o yaml` and find `ownerReferences`. That's
  how `kubectl delete deployment` knows what else to delete.
