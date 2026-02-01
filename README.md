# Istio Gateway + Fortio Benchmark

This repository provisions a local **Kind** Kubernetes cluster with
**Istio** installed, deploys:

-   An example `hello` service exposed through an Istio **Gateway** +
    **VirtualService**
-   A `fortio` pod (without sidecar) for load testing
-   Convenient `make` targets for cluster lifecycle and port-forwarding

------------------------------------------------------------------------

## Prerequisites

Install the following tools:

-   [Docker](https://docs.docker.com/get-docker/)
-   [kind](https://kind.sigs.k8s.io/)
-   [kubectl](https://kubernetes.io/docs/tasks/tools/)
-   [istioctl](https://istio.io/latest/docs/setup/getting-started/#download)
-   `jq` (used by the Makefile)

------------------------------------------------------------------------

## Quick Start

### 1. Create the cluster

``` bash
make cluster
```

This will:

1.  Create a Kind cluster named `istio`
2.  Remove the default control-plane taint
3.  Install Metrics Server
4.  Install Istio (`demo` profile)
5.  Apply `manifests.yaml`

------------------------------------------------------------------------

### 2. Check status

``` bash
make status
```

------------------------------------------------------------------------

### 3. Start port-forwarding

``` bash
make pf
```

This starts two background port-forwards:

  Component              Local Port   Cluster Port
  ---------------------- ------------ --------------
  Istio IngressGateway   `8080`       `80`
  Fortio Service         `8081`       `8080`

PID files are stored as:

-   `.portforward.pid`
-   `.fortioportforward.pid`

------------------------------------------------------------------------

### 4. Test the Hello service

Once port-forward is running:

``` bash
curl http://localhost:8080/
```

Expected output:

    OK

------------------------------------------------------------------------

### 5. Run Fortio load test

Open Fortio UI:

``` bash
open http://localhost:8081/
```

n the UI, use the following target URL:
```bash
http://istio-ingressgateway.istio-system.svc
```

Or run CLI test:

``` bash
fortio load -qps 0 -c 200 -t 120s http://localhost:8080/
```

| Tip: -qps 0 means “run as fast as possible”.

------------------------------------------------------------------------

### 6. Stop port-forwards

``` bash
make pfs
```

------------------------------------------------------------------------

### 7. Delete the cluster

``` bash
make delete
```

------------------------------------------------------------------------

## Measuring CPU / Memory Usage During Load

This setup does not include Prometheus, Grafana, or Istio telemetry addons.

To monitor CPU and memory usage during a Fortio run, use Kubernetes Metrics Server
(which is installed automatically by make cluster).

### Pod-level CPU / memory (Istio components)

```bash
kubectl -n istio-system top pod
```

### Node-level CPU / memory

```bash
kubectl top nodes
```

------------------------------------------------------------------------

## Tuning Experiments (IngressGateway)

A useful experiment is to adjust replicas and resource limits/requests for the Istio IngressGateway.

Target workload:
* Namespace: `istio-system`
* Deployment: `istio-ingressgateway`

### Scale replicas

```bash
kubectl -n istio-system scale deployment istio-ingressgateway --replicas=2
```

### Change CPU/memory requests & limits

Edit interactively:
```bash
kubectl -n istio-system edit deployment istio-ingressgateway
```

Or patch resources (example values):

```bash
kubectl -n istio-system patch deployment istio-ingressgateway --type='json' -p='[
  {"op":"replace","path":"/spec/template/spec/containers/0/resources","value":{
    "requests":{"cpu":"200m","memory":"256Mi"},
    "limits":{"cpu":"1000m","memory":"512Mi"}
  }}
]'
```

------------------------------------------------------------------------

## Notes

-   Fortio runs on the worker node with a taint/toleration setup.
-   Istio sidecar injection is disabled for Fortio
    (`sidecar.istio.io/inject: "false"`).
-   Gateway and VirtualService expose the `hello` service on `/`.

------------------------------------------------------------------------

## Troubleshooting

-   If port-forward fails, ensure no process is already using ports
    `8080` or `8081`.
-   If Istio pods are not ready, check:

``` bash
kubectl get pods -n istio-system
```

-   To re-apply manifests:

``` bash
kubectl apply -f manifests.yaml
```
