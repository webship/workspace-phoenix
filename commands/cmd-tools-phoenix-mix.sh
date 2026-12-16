#!/usr/bin/env bash

# Installed by the Phoenix plugin (plugins.sh --install phoenix); __WORKSPACE__ is the workspace it was installed into.
#
# mix for a Phoenix app of this workspace, in its container: what the app is, a mix task, compiled
# for production and served again, the development server, a restart, and the default accounts.

# Bootstrap.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

distribution_name="phoenix";

ARGPARSE_DESCRIPTION="Run mix for a Phoenix app of __WORKSPACE__: status, a mix task, the production build, the development server, the default accounts"
source ${WORKSPACE_SCRIPTS}/plugins/phoenix/args/arg-phoenix-mix.sh || exit 1 ;

shift $#;

phoenix_mix_tool ;
