# crontab

A Kubernetes controller, written in Swift, that turns `CronTab` custom resources into
`batch/v1` CronJobs and reports their state back.

A `CronTab` is a schedule, an image and a replica count. For each one the controller keeps a
single owned CronJob in step with it.

```yaml
apiVersion: labsonline.ca/v1alpha1
kind: CronTab
metadata:
  name: new-cron
spec:
  cronSpec: "*/5 * * * *" # five-field cron expression, used as the CronJob schedule
  image: busybox:1.37 # image each job runs
  replicas: 2 # pods per scheduled job
```

## Features

- **One CronJob per CronTab**, created and updated to match the spec.
- **Drift repair.** If someone edits or deletes the CronJob, the controller puts it back.
- **Garbage collection.** Each CronJob has an `ownerReference` to its CronTab, so deleting the
  CronTab removes the CronJob, its jobs and their pods without any cleanup code.
- **Status.** `kubectl get crontab` shows the schedule, image, replicas, active jobs and last
  schedule time, mirrored from the CronJob through the `/status` subresource.
- **No overlapping runs.** CronJobs use `concurrencyPolicy: Forbid`, so a stuck job does not
  pile up behind new ones.
- **Graceful shutdown.** SIGINT and SIGTERM cancel the watches and close the client cleanly.

## Prerequisites

- Kubernetes 1.32 or later, and `kubectl` configured for the cluster.
- For development: Swift 6.4 and Xcode.
- For the image: Docker with BuildKit, and an SSH agent with access to the private
  `swift-service-kit` repository.
- For the chart: Helm 3 or later.

## Installation

The [Helm chart](chart) installs the CRD from its `crds/` directory, and can deploy the
controller and create CronTabs from values.

```shell
# Just the CRD, and CronTabs from `crontabs` (the controller runs elsewhere, e.g. your laptop):
helm install crontab chart --namespace crontab-system --create-namespace

# The CRD plus the controller running in the cluster:
helm install crontab chart --namespace crontab-system --create-namespace \
  --set controller.enabled=true
```

Create CronTabs through the chart by listing them in values:

```yaml
crontabs:
  - name: new-cron
    cron: "*/5 * * * *"
    image: busybox:1.37
    replicas: 2
```

With `controller.enabled=true` the chart also creates the ServiceAccount, ClusterRole,
ClusterRoleBinding and PodDisruptionBudget. Keep `controller.replicaCount` at 1: there is no
leader election. See [`chart/values.yaml`](chart/values.yaml) for every option.

Helm installs a CRD once and never upgrades or deletes it. To change the CRD later, apply it
yourself with `kubectl apply -f config/crd.yaml`.

## Usage

```shell
kubectl apply -f hack/crontab.yaml
kubectl get crontab,cronjob
```

```text
NAME       SCHEDULE      IMAGE             REPLICAS   ACTIVE   LAST SCHEDULE   AGE
new-cron   */5 * * * *   rancher/kubectl   2          1        19s             5m
```

Delete the CronTab and the CronJob goes with it:

```shell
kubectl delete crontab new-cron
```

## Development

During development the controller runs outside the cluster and uses your current kubeconfig
context, so only the CRD needs to be in the cluster. The controller does not install it; it
checks for it at startup and exits with an explanatory error if it is missing.

```shell
kubectl apply -f config/crd.yaml
```

Then run the `CronTab` scheme from Xcode. Press Ctrl-C to stop it.

### Tests

The tests cover the pure logic (the CronTab to CronJob mapping, drift detection, status and
coding) and need no cluster. Run them from Xcode, or:

```shell
xcodebuild test -scheme CronTab -destination 'platform=macOS'
```

### Documentation

The DocC catalog lives in `Sources/Documentation.docc`. Build it from Xcode with
**Product > Build Documentation**.

### Container image

`swift-service-kit` is private, so forward your SSH agent:

```shell
docker buildx build --ssh default --platform linux/arm64 --build-arg VERSION=v0.1.0 \
  -t ghcr.io/labsonline/crontab:v0.1.0 .
```

The build runs the tests, then builds a release binary with the Swift runtime linked in and
copies it into the `swift:slim` image as a non-root user. Pass
`--platform linux/amd64,linux/arm64` with `--push` for a multi-architecture image. riscv64 is
not built because the Swift images do not publish it.

The image is built against glibc rather than Swift's static Linux SDK because Yams 5.4.0 does
not compile for the static SDK, and `swiftkube/client` does not yet allow a newer Yams. The
Dockerfile explains this and when to revisit it.

## License

This project is licensed under the GNU General Public License v3.0 - see
[LICENSE](LICENSE) for details.
