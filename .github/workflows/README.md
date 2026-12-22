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

### Main and release branch CI - [ci-main](ci-main.yaml)

On eligible pushes to `main` and `release/*`, the workflow runs Go and C# unit tests, then uses Skaffold to deploy the sample to GKE and run a smoke test. See the workflow for its path exclusions. For release builds, see the Manual Release Builder section below.

### Cleanup - [cleanup.yaml](cleanup.yaml)

This workflow runs on an hourly schedule (and can be triggered manually via `workflow_dispatch`) to delete PR-specific GKE namespaces (`pr<N>`) in the test cluster for pull requests that have been closed or merged.

### Manual Release Builder - [make-release.yaml](make-release.yaml)

This workflow is manually triggered via the `workflow_dispatch` event to automate the release process. When run, it:
1. Validates the release version format.
2. Automates the build and push of container images to Google Cloud Build.
3. Automatically regenerates Kubernetes manifests and Kustomize bases.
4. Packages and pushes the Helm chart.
5. Branches and tags the repository.
6. Opens a new Pull Request targeting `main` with the release checklist.
