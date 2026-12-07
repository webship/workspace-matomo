#!/usr/bin/env bash

# Installed by the Matomo plugin (plugins.sh --install matomo); __WORKSPACE__ is the workspace it was installed into.
#
# A Matomo site of this folder: what it is and its counts; --add-users and --cancel-users the default accounts;
# --sample-data the test pages' visits, a goal and a segment; --archive the reports; --tidy what a test run left;
# --run a command of Matomo's console.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

ARGPARSE_DESCRIPTION="A Matomo site of __WORKSPACE__: what it is, its accounts, its sample data, its reports"
# The args file comes with the plugin: core/scripts/plugins/matomo/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/matomo/args/arg-matomo-cli.sh || exit 1 ;

shift $#;

matomo_cli_tool ;
