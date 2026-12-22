#!/usr/bin/env bash

# Copyright 2019 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# This script creates a new release by:
# - 1. building/pushing images
# - 2. injecting tags into YAML manifests
# - 3. packaging and pushing the Helm chart
# - 4. creating and pushing a release branch (tag is created on main after PR merge).

set -euo pipefail
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT=$SCRIPT_DIR/../..
[[ -n "${DEBUG:-}" ]] && set -x

log() { echo "$1" >&2; }
fail() { log "$1"; exit 1; }

TAG="${TAG:?TAG env variable must be specified}"
REPO_PREFIX="${REPO_PREFIX:?REPO_PREFIX env variable must be specified e.g. us-central1-docker.pkg.dev\/online-boutique-ci\/microservices-demo}"
PROJECT_ID="${PROJECT_ID:?PROJECT_ID env variable must be specified e.g. online-boutique-ci}"

if [[ ! "${TAG}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    fail "\$TAG must match format vX.Y.Z, e.g. v0.10.8 (got: ${TAG})"
fi

# ensure there are no uncommitted changes
if [[ $(git status -s | wc -l) -gt 0 ]]; then
    fail "error: can't have uncommitted changes"
fi

# fail fast before building or pushing artifacts if tag or release branch already exists
if git ls-remote --exit-code --tags origin "refs/tags/${TAG}" >/dev/null 2>&1; then
    fail "error: tag ${TAG} already exists on origin"
fi
if git ls-remote --exit-code --heads origin "refs/heads/release/${TAG}" >/dev/null 2>&1; then
    fail "error: branch release/${TAG} already exists on origin"
fi
if git show-ref --verify --quiet "refs/heads/release/${TAG}"; then
    fail "error: local branch release/${TAG} already exists"
fi

# make sure local source is up to date
git checkout main
git pull --ff-only

# build and push images
"${SCRIPT_DIR}"/make-docker-images.sh

# update yaml
"${SCRIPT_DIR}"/make-release-artifacts.sh

# package and push helm chart
"${SCRIPT_DIR}"/make-helm-chart.sh

# create git release branch and push upstream (tag is created on main after the PR merges)
git checkout -b "release/${TAG}"
git add "${REPO_ROOT}/release/"
git add "${REPO_ROOT}/kustomize/base/"
git add "${REPO_ROOT}/helm-chart/"
git commit --allow-empty -m "Release $TAG"
log "Pushing k8s manifests to release/${TAG}..."
git push --set-upstream origin "release/${TAG}"

log "Successfully pushed release/${TAG}."
