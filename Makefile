CLUSTER_NAME := istio
KIND_CONFIG  := kind-config.yaml
PF_PID_FILE := .portforward.pid
PF_LOCAL_PORT := 8080
PF_CLUSTER_PORT := 80
PF_NAMESPACE := istio-system
PF_SERVICE := istio-ingressgateway

FORTIO_PID_FILE := .fortioportforward.pid
FORTIO_LOCAL_PORT := 8081
FORTIO_PORT := 8080
FORTIO_NAMESPACE := default
FORTIO_SERVICE := fortio

.DEFAULT_GOAL := status

.PHONY: cluster delete status istio gateway pf pfs

## Create kind cluster
cluster:
	@echo "▶ Checking if kind cluster '$(CLUSTER_NAME)' exists..."
	@if kind get clusters | grep -q "^$(CLUSTER_NAME)$$"; then \
		echo "✅ Cluster '$(CLUSTER_NAME)' already exists."; \
	else \
		echo "🚀 Creating cluster '$(CLUSTER_NAME)'..."; \
		kind create cluster --name $(CLUSTER_NAME) --config $(KIND_CONFIG); \
	fi
	@kubectl get node istio-control-plane -o json | \
		jq -r '.spec.taints[]? | select(.key=="node-role.kubernetes.io/control-plane") | .key + ":" + .effect' | \
		xargs -I{} -r -n 1 kubectl taint node istio-control-plane --overwrite=true {}-
	@echo "▶ Installing Metrics Server..."
	@kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
	@kubectl -n kube-system patch deployment metrics-server \
		--type='json' \
		-p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value":"--kubelet-insecure-tls"}]'
	@echo "✅ Metrics Server installed"
	@echo "▶ Installing Istio into cluster '$(CLUSTER_NAME)'..."
	@istioctl install --set profile=demo -y
	@echo "▶ Applying Manifests ..."
	@kubectl apply -f manifests.yaml

## Delete kind cluster
delete: pfs
	@echo "🗑 Deleting cluster '$(CLUSTER_NAME)'..."
	@kind delete cluster --name $(CLUSTER_NAME)

## Show cluster status
status: 
	@echo "▶ Kind clusters:"
	@if kind get clusters | grep -q "^$(CLUSTER_NAME)$$"; then \
		kind get clusters; \
		echo ""; \
		echo "▶ Kubernetes nodes:"; \
		kubectl get nodes; \
	else \
		echo "⚠ Cluster '$(CLUSTER_NAME)' does not exist."; \
		echo "Run 'make cluster' first."; \
	fi

## Start port-forward to ingressgateway (background)
pf:
	@echo "▶ Starting port-forward from $(PF_SERVICE) $(PF_NAMESPACE) $(PF_CLUSTER_PORT) → localhost:$(PF_LOCAL_PORT)..."
	@if [ -f $(PF_PID_FILE) ] && kill -0 $$(cat $(PF_PID_FILE)) 2>/dev/null; then \
		echo "⚠ Port-forward already running with PID $$(cat $(PF_PID_FILE))"; \
	else \
		kubectl -n $(PF_NAMESPACE) port-forward svc/$(PF_SERVICE) $(PF_LOCAL_PORT):$(PF_CLUSTER_PORT) > /dev/null 2>&1 & \
		echo $$! > $(PF_PID_FILE); \
		sleep 1; \
		echo "✅ Port-forward started with PID $$(cat $(PF_PID_FILE))"; \
	fi

	@echo "▶ Starting port-forward from $(FORTIO_SERVICE) $(FORTIO_NAMESPACE) $(FORTIO_CLUSTER_PORT) → localhost:$(FORTIO_LOCAL_PORT)..."
	@if [ -f $(FORTIO_PID_FILE) ] && kill -0 $$(cat $(FORTIO_PID_FILE)) 2>/dev/null; then \
		echo "⚠ Port-forward already running with PID $$(cat $(FORTIO_PID_FILE))"; \
	else \
		kubectl -n $(FORTIO_NAMESPACE) port-forward svc/$(FORTIO_SERVICE) $(FORTIO_LOCAL_PORT):$(FORTIO_PORT) > /dev/null 2>&1 & \
		echo $$! > $(FORTIO_PID_FILE); \
		sleep 1; \
		echo "✅ Port-forward started with PID $$(cat $(FORTIO_PID_FILE))"; \
	fi

## Stop port-forward
pfs:
	@echo "▶ Stopping port-forward..."
	@echo "▶ Stopping port-forward..."
	@if [ -f $(PF_PID_FILE) ]; then \
		PID=$$(cat $(PF_PID_FILE)); \
		if kill -0 $$PID 2>/dev/null; then \
			kill $$PID; \
			echo "✅ Port-forward stopped (PID $$PID)"; \
		else \
			echo "⚠ No running port-forward found"; \
		fi; \
		rm -f $(PF_PID_FILE); \
	else \
		echo "⚠ No port-forward PID file found"; \
	fi
	@if [ -f $(FORTIO_PID_FILE) ]; then \
		PID=$$(cat $(FORTIO_PID_FILE)); \
		if kill -0 $$PID 2>/dev/null; then \
			kill $$PID; \
			echo "✅ Port-forward stopped (PID $$PID)"; \
		else \
			echo "⚠ No running port-forward found"; \
		fi; \
		rm -f $(FORTIO_PID_FILE); \
	else \
		echo "⚠ No port-forward PID file found"; \
	fi
