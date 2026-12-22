#!/usr/bin/env bats
# Tests for render_helm_chart in .mise/lib/helm.sh
#
# `helm` is stubbed to emit a fixed multi-document manifest; `yq` (mikefarah v4)
# is used for real since the split/namespace-injection logic depends on it.

setup() {
  load 'test_helper/common-setup'
  _common_setup

  if ! yq --version 2>/dev/null | grep -q mikefarah; then
    skip "mikefarah/yq v4 is required"
  fi

  export HELM_LOG="${BATS_TEST_TMPDIR}/helm.log"
  export HELM_FIXTURE="${BATS_TEST_TMPDIR}/rendered.yaml"
  cat > "${HELM_FIXTURE}" <<'EOF'
---
# Source: demo/templates/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo # trailing comment
spec:
  replicas: 1
---
# Source: demo/templates/service.yaml
apiVersion: v1
kind: Service
metadata:
  name: demo
  namespace: explicit-ns
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: demo-reader
---
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: widgets.example.com
---
EOF

  # helm stub: logs argv; `template` prints the fixture (or fails if HELM_FAIL=1)
  _stub helm '
echo "$*" >> "${HELM_LOG}"
if [ "$1" = "template" ]; then
  [ "${HELM_FAIL:-0}" = "1" ] && { echo "boom" >&2; exit 1; }
  cat "${HELM_FIXTURE}"
fi
exit 0
'

  CHART_DIR="${BATS_TEST_TMPDIR}/charts/demo"
  mkdir -p "${CHART_DIR}"
  echo "name: demo" > "${CHART_DIR}/Chart.yaml"
  echo "replicas: 1" > "${CHART_DIR}/values.yaml"
  OUT_DIR="${BATS_TEST_TMPDIR}/out"

  source "${MISE_LIB_DIR}/helm.sh"
}

@test "render_helm_chart: requires --chart and --chart-path" {
  run render_helm_chart --chart demo
  assert_failure
  assert_output --partial "--chart and --chart-path are required"
}

@test "render_helm_chart: rejects unknown arguments" {
  run render_helm_chart --chart demo --chart-path "${CHART_DIR}" --bogus
  assert_failure
  assert_output --partial "Unknown argument to render_helm_chart: --bogus"
}

@test "render_helm_chart: passes namespace, values, kube-version and api-versions to helm template" {
  run render_helm_chart --chart stack --chart-path "${CHART_DIR}" --kube-version "v1.33.0" --api-versions "a/v1,b/v2"
  assert_success
  run cat "${HELM_LOG}"
  assert_output "template stack ${CHART_DIR} -f ${CHART_DIR}/values.yaml --include-crds --namespace argocd --kube-version v1.33.0 --api-versions a/v1,b/v2"
}

@test "render_helm_chart: omits -f when chart has no values.yaml" {
  rm "${CHART_DIR}/values.yaml"
  run render_helm_chart --chart demo --chart-path "${CHART_DIR}"
  assert_success
  run cat "${HELM_LOG}"
  assert_output "template demo ${CHART_DIR} --include-crds --namespace demo"
}

@test "render_helm_chart: --build-deps runs helm dependency build" {
  run render_helm_chart --chart demo --chart-path "${CHART_DIR}" --build-deps
  assert_success
  run head -n 1 "${HELM_LOG}"
  assert_output "dependency build --skip-refresh"
}

@test "render_helm_chart: persists output when --output-file is set" {
  run render_helm_chart --chart demo --chart-path "${CHART_DIR}" --output-file "${OUT_DIR}/demo/manifests.yaml"
  assert_success
  assert [ -s "${OUT_DIR}/demo/manifests.yaml" ]
  run grep -c "kind:" "${OUT_DIR}/demo/manifests.yaml"
  assert_output "4"
}

@test "render_helm_chart: persists output when --raw-output-file alias is set" {
  run render_helm_chart --chart demo --chart-path "${CHART_DIR}" --raw-output-file "${OUT_DIR}/raw/demo.yaml"
  assert_success
  assert [ -s "${OUT_DIR}/raw/demo.yaml" ]
  run grep -c "kind:" "${OUT_DIR}/raw/demo.yaml"
  assert_output "4"
}

@test "render_helm_chart: strips trailing blank lines on templates and EOF while preserving CRD spacing" {
  cat > "${HELM_FIXTURE}" <<'EOF'
---
# Source: demo/crds/widgets.yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: widgets.example.com

---
# Source: demo/templates/configmap-1.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: first


---
# Source: demo/templates/configmap-2.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: second


EOF
  run render_helm_chart --chart demo --chart-path "${CHART_DIR}" --output-file "${OUT_DIR}/demo/manifests.yaml"
  assert_success
  run cat "${OUT_DIR}/demo/manifests.yaml"
  assert_output "---
# Source: demo/crds/widgets.yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: widgets.example.com

---
# Source: demo/templates/configmap-1.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: first
---
# Source: demo/templates/configmap-2.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: second"
}

@test "render_helm_chart: helm template failure returns non-zero and removes output file" {
  HELM_FAIL=1 run render_helm_chart --chart demo --chart-path "${CHART_DIR}" --output-file "${OUT_DIR}/manifests.yaml"
  assert_failure
  assert_output --partial "Failed helm template for demo"
  assert_output --partial "boom"
  assert [ ! -e "${OUT_DIR}/manifests.yaml" ]
}

@test "helm_init: normalizes and deduplicates chart file paths" {
  local repo="${BATS_TEST_TMPDIR}/helm-repo"
  mkdir -p "${repo}/clusters/cl01tl/helm/actual/templates" "${repo}/clusters/cl01tl/helm/grafana"
  touch "${repo}/clusters/cl01tl/helm/actual/Chart.yaml" "${repo}/clusters/cl01tl/helm/grafana/Chart.yaml"

  helm_init \
    --main-dir "${repo}" \
    clusters/cl01tl/helm/actual/values.yaml \
    clusters/cl01tl/helm/actual/templates/deploy.yaml \
    "${repo}/clusters/cl01tl/helm/grafana/Chart.yaml"

  assert_equal "${#CHARTS[@]}" "2"
  assert_equal "${CHARTS[0]}" "actual"
  assert_equal "${CHARTS[1]}" "grafana"
}
