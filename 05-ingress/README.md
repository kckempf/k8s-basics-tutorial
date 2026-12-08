# 05 Ingress, and why it needs a controller

A Service is reachable inside the cluster. To let HTTP traffic in from outside,
you write a routing rule: "requests for `web.local` go to the `web` Service".
But a rule does nothing by itself. Something has to read it and route the
traffic. That something is an **ingress controller**, and unlike the
controllers so far, it doesn't come with the cluster: you install one.

We use **Traefik**, which has its own routing object, the **IngressRoute**.

Needs: the `web` Deployment (step 2) and Service (step 4), and `helm`.

## Try the rule before there's a controller

```bash
kubectl apply -f 05-ingress/ingressroute.yaml
```

It fails: `no matches for kind "IngressRoute"`. The API server has never heard
of an IngressRoute. It isn't a built-in Kubernetes type; it's a **custom
resource** (CRD) that Traefik adds when you install it. A controller often
brings its own object types with it.

## Install the controller

Traefik is installed with its Helm chart. Helm is a package manager for
Kubernetes: one command creates the Deployment, Service, CRDs and permissions.

```bash
helm repo add traefik https://traefik.github.io/charts
helm install traefik traefik/traefik --version 42.1.2 \
  --namespace traefik --create-namespace --kube-context minikube --wait
kubectl get pods,services -n traefik
```

Traefik is a Deployment and a Service like any other app. Its Service is type
`LoadBalancer`: in production that creates a cloud load balancer. Minikube has
none, so `EXTERNAL-IP` stays `<pending>`, and we'll reach Traefik with a
port-forward instead.

Now apply the rule again. This time it's accepted:

```bash
kubectl apply -f 05-ingress/ingressroute.yaml
kubectl get ingressroute web
```

## Send a request through it

Forward a local port to Traefik (leave it running in its own terminal):

```bash
kubectl port-forward -n traefik service/traefik 8080:80
```

Then from another terminal:

```bash
curl -H 'Host: web.local' http://localhost:8080/    # → Hello from web-...
curl http://localhost:8080/                         # → 404: no rule matches this host
```

Traefik chose the backend from the `Host` header, using your rule. Run the
first `curl` a few times: the requests still spread across the `web` Pods,
because Traefik sends them to the Service's ready endpoints from step 4.

## IngressRoute, Ingress and the Gateway API

There are three ways to write this rule, and you'll meet all of them:

- **Ingress** is the built-in Kubernetes type. Every controller understands it,
  but it's frozen and can't express much without controller-specific
  annotations.
- **IngressRoute** is Traefik's own type. It can express more (middlewares,
  priorities, TCP routes), but only Traefik reads it. It's what we use.
- **Gateway API** (`Gateway` and `HTTPRoute`) is the newer Kubernetes standard
  that replaces Ingress. Traefik supports it too. See
  https://gateway-api.sigs.k8s.io/.

Whichever you write, the lesson is the same: the object is only a description,
and nothing happens until a controller reads it.

## Try this

- Add a second route for host `hello.local` pointing at a Service named
  `nope`, apply it and `curl -H 'Host: hello.local' http://localhost:8080/`.
  What comes back? `kubectl logs -n traefik deployment/traefik` says why.
- Scale Traefik to zero (`kubectl scale deployment traefik -n traefik
  --replicas=0`). The IngressRoute is still there, but nothing routes. Scale it
  back to 1.
