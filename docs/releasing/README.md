# Releasing Online Boutique

This document walks through the process of creating a new release of Online Boutique.

## Choose the next release version

Choose the next logical [release tag](https://github.com/GoogleCloudPlatform/microservices-demo/releases) using [semantic versioning](https://semver.org/): `vX.Y.Z`.

- Update the minor version (`Y`) if the release includes significant feature changes.
- Update the patch version (`Z`) for bug-fix releases or standard maintenance releases.

## Create the release branch and pull request

The preferred way to cut a release is to run the **Manual Release Builder** GitHub Actions workflow.

> **Note:** Both the workflow and the local script build and push the versioned container images (`:vX.Y.Z` and `:sample-public-image-vX.Y.Z`, `linux/amd64` via Cloud Build) and the Helm chart (`X.Y.Z`) to Artifact Registry *before* the release pull request is merged. Make sure `main` CI is green before starting a release.

### Option 1 (recommended): Trigger the GitHub Actions workflow

No local tools (`gcloud`, `helm`, `gsed`) are required for this option.

**Via GitHub UI:**
1. Go to the **Actions** tab of the repository on GitHub.
2. Select **Manual Release Builder** from the left sidebar.
3. Click **Run workflow** and fill in the parameters:
   - **The release version (e.g., v0.10.8)**: Set `vX.Y.Z`.
   - **The repository prefix for container images**: Defaults to `us-central1-docker.pkg.dev/online-boutique-ci/microservices-demo`.
   - **The Google Cloud Project ID for the release CI**: Defaults to `online-boutique-ci`.
4. Click **Run workflow**.

**Or via `gh` CLI:**
```sh
gh workflow run make-release.yaml \
  -R GoogleCloudPlatform/microservices-demo \
  --ref main \
  -f version=vX.Y.Z
```

This workflow (typically ~4–6 minutes with parallel Cloud Build) will:
1. Validate the version format and fail fast if tag `vX.Y.Z` or branch `release/vX.Y.Z` already exists.
2. Build and push container images for all services in parallel on Google Cloud Build.
3. Regenerate `release/kubernetes-manifests.yaml`, `release/istio-manifests.yaml`, and `kustomize/base/*.yaml` in deterministic order.
4. Package and push the Helm chart to `oci://us-docker.pkg.dev/online-boutique-ci/charts`.
5. Commit and push the new `release/vX.Y.Z` branch attributed to your GitHub account.
6. Either open the pull request automatically (if the optional `RELEASE_PAT` secret is configured) or print a pre-filled one-click PR link and `gh pr create` command in the workflow's **Job Summary**.

> **Why opening the PR under your account matters:** When `RELEASE_PAT` is not configured, opening a PR with the default `GITHUB_TOKEN` sets the PR opener to `github-actions[bot]` (which fails the `cla/google` check) and suppresses all `pull_request` CI workflows (`ci-pr`, `deploy-pr`, `helm-chart-ci`, `kustomize-build-ci`, `kubevious-manifests-ci`). Use the link or `gh pr create` command from the job summary to open the PR under your account.

### Option 2: Run the release script locally

If you need to run the release process from your local machine:

1. Ensure the following tools are in your `PATH`:
   - `gcloud`
   - `helm`
   - `gsed` (macOS: install via `brew install gnu-sed`; Linux scripts automatically fall back to `sed`)
2. Authenticate `gcloud` and Docker for both the container image and Helm chart registries:

   ```sh
   gcloud auth login
   gcloud auth configure-docker us-central1-docker.pkg.dev,us-docker.pkg.dev
   ```

3. Run `make-release.sh` from the repository root:

   ```sh
   export TAG=vX.Y.Z # New version (e.g. v0.10.8)
   export REPO_PREFIX=us-central1-docker.pkg.dev/online-boutique-ci/microservices-demo
   export PROJECT_ID=online-boutique-ci
   ./docs/releasing/make-release.sh
   ```

4. Open a pull request from `release/vX.Y.Z` targeting `main` (via the GitHub UI or `gh pr create`).

### Review and merge the release pull request

Opening the pull request triggers all CI checks (unit tests, GKE staging deployment, Helm chart linting/templating, Kustomize builds, Kubevious validation, and CLA/header checks).

1. Wait for all checks to pass and get the PR approved.
2. Merge the pull request into `main`. **Do not delete the `release/vX.Y.Z` branch** when merging.

## Publish release notes

Once the pull request is merged, the **Tag Release on Merge** workflow (`.github/workflows/tag-release.yaml`) automatically tags the merged commit on `main` with `vX.Y.Z` and advances the floating major tag (for example, `v0`) when `vX.Y.Z` is the latest release in that major series.

1. Open the [tags page](https://github.com/GoogleCloudPlatform/microservices-demo/tags), click the `...` menu on `vX.Y.Z`, and select **Create release** (or create the release directly from the GitHub Releases UI once the tag appears).
2. Add release notes summarizing changes since the previous release (features, fixes, security/dependency updates). See previous [releases](https://github.com/GoogleCloudPlatform/microservices-demo/releases) for style examples.

> **Note:** No assets need to be uploaded manually; GitHub attaches source archives automatically from the tag.

## Deploy to the production environment

Once the release is merged and published, update the live production demo environment.

**Prerequisites:** Ensure `gcloud`, `kubectl`, and `gke-gcloud-auth-plugin` are installed locally (for example, via `gcloud components install kubectl gke-gcloud-auth-plugin` or your OS package manager).

1. Make sure your local `main` branch is synced to the merged release commit:

   ```sh
   git checkout main
   git pull --ff-only origin main
   ```

2. Connect to the [online-boutique-release GKE cluster](https://pantheon.corp.google.com/kubernetes/clusters/details/us-central1-c/online-boutique-release/details?project=online-boutique-ci):

   ```sh
   gcloud container clusters get-credentials online-boutique-release \
     --zone us-central1-c --project online-boutique-ci
   ```

3. Apply `release/kubernetes-manifests.yaml` from the tagged commit on `main`:

   ```sh
   kubectl apply -f ./release/kubernetes-manifests.yaml
   ```

4. Re-apply the production `frontend` Service overlay to restore the Cloud Armor `BackendConfig` and NEG annotations (applying `release/kubernetes-manifests.yaml` overwrites `service/frontend` with empty annotations):

   ```sh
   kubectl apply -f ./.github/release-cluster/frontend-service.yaml
   ```

   See [.github/release-cluster/README.md](../../.github/release-cluster/README.md) for the full production Ingress, ManagedCertificate, and Cloud Armor configuration.

5. Remove objects not used in the production Ingress setup:

   ```sh
   kubectl delete service frontend-external --ignore-not-found
   kubectl delete deployment loadgenerator --ignore-not-found
   ```

6. Wait for all deployments to roll out cleanly:

   ```sh
   kubectl rollout status \
     deployment/adservice \
     deployment/cartservice \
     deployment/checkoutservice \
     deployment/currencyservice \
     deployment/emailservice \
     deployment/frontend \
     deployment/paymentservice \
     deployment/productcatalogservice \
     deployment/recommendationservice \
     deployment/redis-cart \
     deployment/shippingservice \
     --timeout=300s
   ```

7. Verify that [cymbal-shops.retail.cymbal.dev](https://cymbal-shops.retail.cymbal.dev) loads and functions properly.

   > **Note:** After the `frontend` pod rolls over, GCE Ingress NEG health checks can take ~30–60 seconds to mark the new endpoint `HEALTHY` (brief `502` responses during that window are expected). You can check backend status with `kubectl describe ingress frontend-ingress`.

## Update major tags (fallback)

The **Tag Release on Merge** workflow automatically updates the floating major tag (for example, `v0`) when the release PR merges to `main`. If you ever need to update it manually:

```sh
export TAG=vX.Y.Z
export MAJOR_TAG=v0 # Update as needed (v0/v1/v2/...)
git checkout main
git pull --ff-only origin main
git tag -fa "${MAJOR_TAG}" -m "Updating ${MAJOR_TAG} to its most recent release: ${TAG}"
git push --force origin "refs/tags/${MAJOR_TAG}"
```

## Announce the new release internally

Once the new release is published and live, announce it via [g/online-boutique-announce](https://groups.google.com/a/google.com/g/online-boutique-announce).

## Aborting or re-cutting a release before merge

If you need to cancel and re-run a release before the PR is merged:

1. Close the open release pull request.
2. Delete the remote (and any local) release branch:

   ```sh
   git push origin --delete "release/vX.Y.Z"
   git branch -D "release/vX.Y.Z" 2>/dev/null || true
   ```

3. Re-run **Manual Release Builder** for `vX.Y.Z`. Re-running overwrites the unpublished `:vX.Y.Z` image tags and `X.Y.Z` Helm chart in Artifact Registry and creates a fresh `release/vX.Y.Z` branch.
