# Reconciliation

How the controller keeps a CronJob in step with each CronTab.

## Overview

``CronTab/ReconcileService`` runs two watches side by side, each as a child task, until a
graceful shutdown (SIGINT or SIGTERM) cancels them.

**Watching CronTabs.** An added or modified CronTab is converged onto its CronJob. The
controller creates the CronJob if it is missing, or updates it if a field it owns differs:
the schedule, concurrency policy, completions, parallelism, container name and image, the
owner reference and the management label. Fields the API server defaults, or that other
actors add, are ignored so they never register as drift.

**Watching CronJobs.** A second watch selects the CronJobs carrying the controller's
`app.kubernetes.io/managed-by` label. It resolves each event to its owning CronTab and
converges again, so a CronJob that is deleted or edited by hand is put back. The same events
carry the CronJob's `active` jobs and `lastScheduleTime`, which feed the status.

### Deletion

Each CronJob has a controller `ownerReference` pointing at its CronTab. Deleting the CronTab
deletes the CronJob, its jobs and their pods through garbage collection, so the controller
does no cleanup of its own. A CronTab that is already being deleted is never reconciled, and
a CronJob whose owner is gone is ignored instead of recreated.

### Status

``CronTab/CronTabStatus`` mirrors the CronJob. It is written through the `/status`
subresource and only when it differs from what is already there. That is what prevents a loop:
the write produces another CronTab event, which finds nothing left to change. Custom resources
require a `resourceVersion` on updates, so a write that conflicts is retried against a fresh
read.

### Errors

A failure while handling one event is logged and skipped so a single bad resource cannot stop
the controller. Only cancellation propagates.
