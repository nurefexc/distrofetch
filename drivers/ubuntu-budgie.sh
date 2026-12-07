#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc
# ubuntu-budgie driver.

set -uo pipefail
# shellcheck source=lib/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=drivers/ubuntu-common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/ubuntu-common.sh"

[[ ${1:-} == check ]] || df_die "usage: $(basename "$0") check <params_json>"
df_ubuntu_family_check "ubuntu-budgie" "${2:-'{}'}"
