#!/usr/bin/env bash

# workspace-name: Phoenix (the official generators: authentication and a live list)

# Installed by the Phoenix plugin (plugins.sh --install phoenix); __WORKSPACE__ is the workspace it was installed into.
#
# Build a Phoenix app in a container, made with the official installer (mix phx.new) and the official
# generators, at https://<name>.ddev.site: the authentication (mix phx.gen.auth: register, log in with a
# password or a link sent by email, settings, log out) and a list of records (a product catalogue),
# live pages by default, or with --views controller pages rendered on each request. With --install
# the app is compiled for production and served; --add-users adds the default accounts.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="phoenix";
distribution_title="Phoenix";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} app in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/phoenix/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/phoenix/args/arg-phoenix.sh || exit 1 ;

shift $#;

phoenix_build ;
