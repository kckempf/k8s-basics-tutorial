# Kubernetes basics: a hands-on tutorial

Six short steps on a local Minikube cluster: Pods, Deployments, labels, Services,
Ingress and the Horizontal Pod Autoscaler. Each step takes 10 to 20 minutes and
builds on the one before, so do them in order.

The idea that ties them together: **every Kubernetes object is a description of
what you want, and a controller keeps changing the cluster until it matches.**
Watch for it in every step.

## Before you start

Run the prerequisite check once, ideally the day before:

```bash
scripts/check-prereqs.sh
```

It checks Docker, `minikube`, `kubectl` and `helm`, starts the cluster and
downloads the images the tutorial uses.

> **Check which cluster kubectl is talking to.** If you also use a work
> cluster, kubectl may point at it. Every command here assumes Minikube:
>
> ```bash
> kubectl config current-context   # should print: minikube
> kubectl config use-context minikube
> ```

Keep a second terminal open running `kubectl get pods -w` while you work. Most of
the lessons are in watching that list change.

## Steps

| Step | You will see |
|---|---|
| [01 Pods](01-pods/) | A Pod is one running container. Delete it and it's gone. |
| [02 Deployments](02-deployments/) | A controller keeps three Pods running, rolls out changes and rolls them back. |
| [03 Labels](03-labels/) | Labels are how a Deployment decides which Pods are its own. |
| [04 Services](04-services/) | A stable name in front of changing Pods, and only the ready ones. |
| [05 Ingress](05-ingress/) | A routing rule does nothing until a controller (Traefik) reads it. |
| [06 HPA](06-hpa/) | A controller that changes `replicas` for you based on CPU. |

## When things go wrong

Breaking the cluster is part of learning it. To start completely fresh:

```bash
minikube delete && minikube start
```

That takes about a minute. Then redo the step you were on (each step's README
lists what it expects to already exist).

To stop Minikube when you're done for the day: `minikube stop`.

## For maintainers

`scripts/smoke-test.sh` runs every step against a throwaway Minikube profile
(`k8s-basics-smoke`) and checks what each README says should happen. Run it after
changing any step. It never uses your current kubectl context.

Known flake: on a freshly created cluster, the step 06 check "cpu-burner
answers /cgi-bin/burn" sometimes gets `Connection refused` from the Service for
over a minute while the Pod is ready and kube-proxy has its rules, then starts
working. It failed on 2 of 3 fresh runs and never on a reused cluster. The
check now also calls the Pod IP directly when it fails, so the next failure
shows whether the Service path or the Pod refused.
