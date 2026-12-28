# GitHub Actions Workflows

This page describes the CI/CD workflows for the Online Boutique app, which run in [Github Actions](https://github.com/GoogleCloudPlatform/microservices-demo/actions).

## Infrastructure

The CI/CD pipelines for Online Boutique run on standard GitHub-hosted runners (Ubuntu). 

We also host a test GKE cluster, which is where the deploy tests run. Every PR has its own namespace in the cluster.

## Workflows

**Note**: In order for the current CI/CD setup to work on your pull request, you must branch directly off the repo (no forks). This is because the Github secrets necessary for these tests aren't copied over when you fork.

### Code Tests - [ci-pr.yaml](ci-pr.yaml)

These tests run on every commit for every open PR, as well as any commit to main / any release branch. Currently, this workflow runs only Go unit tests.


### Deploy Tests- [ci-pr.yaml](ci-pr.yaml)

These tests run on every commit for every open PR, as well as any commit to main / any release branch. This workflow:

1. Creates a dedicated GKE namespace for that PR, if it doesn't already exist, in the PR GKE cluster.
2. Uses `skaffold run` to build and push the images specific to that PR commit. Then skaffold deploys those images, via `kubernetes-manifests`, to the PR namespace in the test cluster.
3. Tests to make sure all the pods start up and become ready.
4. Gets the LoadBalancer IP for the frontend service.
5. Comments that IP in the pull request, for staging.

### Push and Deploy Latest - [push-deploy](push-deploy.yml)

This is the Continuous Deployment workflow, and it runs on every commit to the main branch. This workflow:

1. Builds the container images for every service, tagging as `latest`.
2. Pushes those images to Google Container Registry.

Note that this workflow does not update the image tags used in `release/kubernetes-manifests.yaml` - these release manifests are tied to a stable `v0.x.x` release.

### Cleanup - [cleanup.yaml](cleanup.yaml)

This workflow runs on an hourly schedule (and can be triggered manually via `workflow_dispatch`) to delete PR-specific GKE namespaces (`pr<N>`) in the test cluster for pull requests that have been closed or merged.

### Manual Release Builder - [make-release.yaml](make-release.yaml)

This workflow is manually triggered via `workflow_dispatch` to cut a new release. When run, it:
1. Validates the release version format (`vX.Y.Z`) and verifies that the tag and `release/vX.Y.Z` branch do not already exist.
2. Builds and pushes container images for all services in parallel on Google Cloud Build.
3. Regenerates deterministic Kubernetes/Istio release manifests and Kustomize bases.
4. Packages and pushes the Helm chart to Artifact Registry.
5. Pushes the `release/vX.Y.Z` branch attributed to the triggering maintainer.
6. Opens the release pull request automatically if `RELEASE_PAT` is configured, or prints a pre-filled PR link and `gh pr create` command in the job summary so the maintainer opens the PR directly (passing `cla/google` and triggering all `pull_request` CI workflows).

### Tag Release on Merge - [tag-release.yaml](tag-release.yaml)

This workflow runs on pushes to `main` that modify `helm-chart/Chart.yaml`. When `appVersion` is updated to a new `vX.Y.Z` release version, it automatically creates and pushes the annotated `vX.Y.Z` git tag on `main` and advances the floating major tag (for example, `v0`) if `vX.Y.Z` is the latest release in that major series.
