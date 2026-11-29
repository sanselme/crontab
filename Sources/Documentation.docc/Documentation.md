# ``crontab``

A Kubernetes controller, written in Swift, that turns `CronTab` custom resources into
`batch/v1` CronJobs and reports their state back.

## Overview

A ``CronTab`` is a schedule, an image and a replica count. For each one the controller keeps
a single owned CronJob in step with it: it creates the CronJob, repairs it when someone edits
or deletes it, mirrors its state into the CronTab's ``CronTab/CronTabStatus``, and leaves
cleanup to Kubernetes garbage collection.

The CRD itself is not installed by the controller. Apply `config/crd.yaml` first; the
controller checks for it at startup and stops with ``CronTab/ReconcileError/crdNotInstalled(name:)``
if it is missing.

## Topics

### The resource

- ``CronTab``
- ``CronTab/CronTabSpec``
- ``CronTab/CronTabStatus``
- ``CronTab/CronTabList``

### The controller

- <doc:Reconciliation>
- ``CronTab/ReconcileService``
- ``CronTab/ReconcileError``
- ``CronTab/ownedCronJob()``
