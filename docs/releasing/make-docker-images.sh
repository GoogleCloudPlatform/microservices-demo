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

# Builds and pushes docker image for each demo microservice in parallel on Cloud Build.

set -euo pipefail
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT=$SCRIPT_DIR/../..

log() { echo "$1" >&2; }
fail() { log "$1"; exit 1; }

TAG="${TAG:?TAG env variable must be specified}"
REPO_PREFIX="${REPO_PREFIX:?REPO_PREFIX env variable must be specified}"
PROJECT_ID="${PROJECT_ID:?PROJECT_ID env variable must be specified e.g. online-boutique-ci}"

svcnames=()
build_ids=()
images=()
sample_tags=()
done_flags=()

# Submit all Cloud Build jobs asynchronously first so services build in parallel.
while IFS= read -r dir; do
    svcname="$(basename "${dir}")"
    builddir="${dir}"
    # PR 516 moved cartservice build artifacts one level down to src
    if [[ "${svcname}" == "cartservice" ]]; then
        builddir="${dir}/src"
    fi
    image="${REPO_PREFIX}/${svcname}:${TAG}"
    image_with_sample_public_image_tag="${REPO_PREFIX}/${svcname}:sample-public-image-${TAG}"

    log "Submitting Cloud Build job for ${svcname}: ${image}"
    build_id=$(
        cd "${builddir}"
        gcloud builds submit --project="${PROJECT_ID}" --tag="${image}" --async --format="value(id)"
    )
    if [[ -z "${build_id}" ]]; then
        fail "Failed to submit Cloud Build job for ${svcname}"
    fi
    log "Submitted ${svcname} with build ID: ${build_id}"

    svcnames+=("${svcname}")
    build_ids+=("${build_id}")
    images+=("${image}")
    sample_tags+=("${image_with_sample_public_image_tag}")
    done_flags+=(0)
done < <(find "${REPO_ROOT}/src" -mindepth 1 -maxdepth 1 -type d | LC_ALL=C sort)

total="${#svcnames[@]}"
remaining="${total}"
failed_builds=()

log "Waiting for ${total} Cloud Build jobs to complete..."
while [[ "${remaining}" -gt 0 ]]; do
    sleep 10
    pending_summary=""
    for i in "${!svcnames[@]}"; do
        if [[ "${done_flags[$i]}" -eq 1 ]]; then
            continue
        fi
        svcname="${svcnames[$i]}"
        build_id="${build_ids[$i]}"
        status=$(gcloud builds describe "${build_id}" --project="${PROJECT_ID}" --format="value(status)")
        case "${status}" in
            SUCCESS)
                log "[${svcname}] Cloud Build ${build_id} succeeded. Adding sample-public-image tag..."
                gcloud artifacts docker tags add --quiet "${images[$i]}" "${sample_tags[$i]}"
                done_flags[$i]=1
                remaining=$((remaining - 1))
                ;;
            FAILURE|INTERNAL_ERROR|TIMEOUT|CANCELLED|EXPIRED)
                log "[${svcname}] Cloud Build ${build_id} failed with status: ${status} (https://console.cloud.google.com/cloud-build/builds/${build_id}?project=${PROJECT_ID})"
                failed_builds+=("${svcname}:${build_id}:${status}")
                done_flags[$i]=1
                remaining=$((remaining - 1))
                ;;
            *)
                pending_summary="${pending_summary} ${svcname}(${status})"
                ;;
        esac
    done
    if [[ "${remaining}" -gt 0 ]]; then
        log "Progress: $((total - remaining))/${total} completed. Pending:${pending_summary}"
    fi
done

if [[ "${#failed_builds[@]}" -gt 0 ]]; then
    fail "One or more Cloud Build jobs failed: ${failed_builds[*]}"
fi

log "Successfully built and pushed all ${total} images."
