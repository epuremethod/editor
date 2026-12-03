#!/bin/bash
# @epure/pen releases on its own schedule: `pnpm pub`, `pnpm beta` or `pnpm canary`.
# The steps are in bin/publish-package.sh, shared by the packages.
cd "$(dirname "$0")/.."
TAG_PREFIX=pen-v TITLE=@epure/pen exec ../../bin/publish-package.sh "$@"
