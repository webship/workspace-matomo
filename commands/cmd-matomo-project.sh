#!/usr/bin/env bash

# workspace-name: Matomo (web analytics)

# Installed by the Matomo plugin (plugins.sh --install matomo); __WORKSPACE__ is the workspace it was installed into.
#
# Build a Matomo site in containers on the Workspace's php stack (Apache, PHP and MariaDB), from the release zip this
# plugin pins (its digest checked): on DDEV at https://<name>.ddev.site. With --install Matomo's own web installer runs,
# the workspace account its superuser; with --add-users the default accounts; with --sample-data test pages that carry
# the tracking code, seven days of visits, a goal and a segment.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="matomo";
distribution_title="Matomo";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} site in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/matomo/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/matomo/args/arg-matomo.sh || exit 1 ;

shift $#;

matomo_build ;
