#!/usr/bin/env bash

# Phoenix for the Webship Workspace: make an app with the official installer (mix phx.new) and the
# official generators (the authentication, mix phx.gen.auth, and a list of records, a product
# catalogue), serve it compiled for production or by the development server, run mix on it, add its
# accounts, and wire its step pack into the testing setup.
#
# Placed by `plugins.sh --install phoenix` in core/scripts/plugins/phoenix/functions/, where bootstrap
# sources it after the core's own functions. Everything runs in the project's container (DDEV by
# default), never on the host: Elixir and Erlang/OTP are copied into the web container from the
# official Elixir image when its image is built, the app is in the project's site/ folder, the web
# container serves it as a daemon, the router serves that at the project's address, and the database
# is the project's PostgreSQL. The app sends its mail to the project's mail catcher.
#
# DDEV has no project type for Phoenix, so a Phoenix project is recognised by a file
# (.ddev/config.phoenix.yaml, written by the builder), and four names are the ones the core's tools
# look for:
#   set_phoenix_users          the default accounts               (cmd-tools-add-users.sh <project> phoenix)
#   add_phoenix_users          write them into the app            (the same tool, and --add-users of the builder)
#   cancel_phoenix_users       remove them                        (cmd-tools-cancel-users.sh <project> phoenix)
#   testing_configure_phoenix  the step pack in the testing stack (cmd-tools-testing.sh <project>)

# The step pack a Phoenix app is tested with, and the release line it is required at.
readonly PHOENIX_STEPS_PACKAGE='@webship-js/phoenix-steps';
readonly PHOENIX_STEPS_VERSION='^2.0.2';

# Where the app lives in the web container, and the port its server listens on.
readonly PHOENIX_SITE='/var/www/html/site';
readonly PHOENIX_PORT='4000';

# The official Elixir image Elixir and Erlang/OTP are copied from, and the release of the installer
# (the releases the step pack was proven on: Elixir 1.20, Erlang/OTP 29, Phoenix 1.8).
readonly PHOENIX_ELIXIR_IMAGE='elixir:1.20.5-otp-29-slim';
readonly PHOENIX_NEW_VERSION='1.8.19';

# The files the plugin places with itself in core/scripts/plugins/phoenix/: the script that writes
# the accounts, and the step pack's page that fails.
PHOENIX_ACCOUNTS_SCRIPT="${WORKSPACE_SCRIPTS}/plugins/phoenix/webship_accounts.exs";
PHOENIX_FAILING_CONTROLLER="${WORKSPACE_SCRIPTS}/plugins/phoenix/webship_failing_controller.ex";

# The default accounts, the ones a scenario logs in as. The generated authentication has no roles:
# both can do everything. Accounts are configuration, created once in the app; a test suite never
# creates or deletes one. The app logs in by email; each account is confirmed and has a password.
#   administrator  administrator@example.com
#   editor         editor@example.com
function set_phoenix_users() {
  users=(administrator editor);
  local user ;
  for user in "${users[@]}" ; do
    printf -v "user_${user}_name" '%s' "${user}" ;
    printf -v "user_${user}_mail" '%s' "${user}@example.com" ;
    printf -v "user_${user}_password" '%s' 'dD.123123ddd' ;
  done
}

# Is this folder a Phoenix project? The builder leaves .ddev/config.phoenix.yaml in it.
function phoenix_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.phoenix.yaml" ] ;
}

# Which pages the generators made: live (the default) or controller (.ddev/phoenix-views).
function phoenix_views() {
  local project_path="${1:-.}";
  cat "${project_path}/.ddev/phoenix-views" 2>/dev/null || echo live ;
}

# How the app is served: production or development (.ddev/phoenix-mode).
function phoenix_mode() {
  local project_path="${1:-.}";
  cat "${project_path}/.ddev/phoenix-mode" 2>/dev/null || echo production ;
}

# The MIX_ENV of the mode the app is served in.
function phoenix_mix_env() {
  if [ "$(phoenix_mode)" == 'development' ] ; then echo dev ; else echo prod ; fi
}

# Go to the project a tool was asked about, or say why not.
function phoenix_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! phoenix_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a Phoenix project (it has no .ddev/config.phoenix.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# What the container tool is told about the app: Elixir in the web image, the router sends the
# project's address to the app's server, which the web container runs as a daemon; the web container
# and the database are capped at 1 GB each.
function phoenix_write_ddev_config() {
  local project_path="$1" views="$2";
  mkdir -p "${project_path}/.ddev/web-build" || return 1 ;
  cat > "${project_path}/.ddev/config.phoenix.yaml" <<YAMLEOF
# Phoenix in this project. Written by the Phoenix builder of the workspace; build again rather than
# editing by hand. The web container serves no files of its own: the router sends ports 80 and 443 of
# the project's address to the app's server on port ${PHOENIX_PORT}, which the web container runs as a
# daemon (.ddev/phoenix-serve.sh): compiled for production, or the development server.
webimage_extra_packages: [build-essential, inotify-tools]
web_extra_exposed_ports:
  - name: phoenix
    container_port: ${PHOENIX_PORT}
    http_port: 80
    https_port: 443
web_extra_daemons:
  - name: phoenix
    command: "bash /var/www/html/.ddev/phoenix-serve.sh"
    directory: /var/www/html
web_environment:
  - LANG=C.UTF-8
  - MIX_HOME=/opt/mix
  - HEX_HOME=/opt/hex
YAMLEOF
  cat > "${project_path}/.ddev/web-build/Dockerfile.phoenix" <<DOCKEREOF
# Elixir and Erlang/OTP, copied from the official Elixir image (Debian, like the web image).
# Written by the Phoenix builder of the workspace.
COPY --from=${PHOENIX_ELIXIR_IMAGE} /usr/local/lib/erlang /usr/local/lib/erlang
COPY --from=${PHOENIX_ELIXIR_IMAGE} /usr/local/lib/elixir /usr/local/lib/elixir
COPY --from=${PHOENIX_ELIXIR_IMAGE} /usr/local/bin/rebar3 /usr/local/bin/rebar3
RUN for b in ct_run dialyzer epmd erl erlc escript run_erl to_erl typer; do ln -sf ../lib/erlang/bin/\$b /usr/local/bin/\$b; done \\
 && for b in elixir elixirc iex mix; do ln -sf ../lib/elixir/bin/\$b /usr/local/bin/\$b; done
# The SCTP library Erlang/OTP looks for when it starts (it warns on every command without it).
RUN apt-get update && apt-get install -y --no-install-recommends libsctp1 && rm -rf /var/lib/apt/lists/*
ENV LANG=C.UTF-8 MIX_HOME=/opt/mix HEX_HOME=/opt/hex
RUN mix local.hex --force && mix local.rebar --force && mix archive.install hex phx_new ${PHOENIX_NEW_VERSION} --force \\
 && chmod -R a+rwX /opt/mix /opt/hex
DOCKEREOF
  cat > "${project_path}/.ddev/docker-compose.phoenix-memory.yaml" <<'YAMLEOF'
# A memory cap, so a build on a shared machine never takes more than its share.
# Written by the Phoenix builder of the workspace.
services:
  web:
    mem_limit: 1g
  db:
    mem_limit: 1g
YAMLEOF
  cat > "${project_path}/.ddev/phoenix-serve.sh" <<SERVEEOF
#!/usr/bin/env bash
# Serves the app on port ${PHOENIX_PORT}: compiled for production (MIX_ENV=prod), or the development
# server (MIX_ENV=dev) when .ddev/phoenix-mode says "development". Run by the web container's
# supervisor. Written by the Phoenix builder of the workspace.
mode="\$(cat /var/www/html/.ddev/phoenix-mode 2>/dev/null || echo production)"
cd ${PHOENIX_SITE} 2>/dev/null && [ -f mix.exs ] && [ -f /var/www/html/.ddev/phoenix-env ] || { sleep 5; exit 1; }
set -a; . /var/www/html/.ddev/phoenix-env; set +a
if [ "\$mode" = "development" ]; then
  export MIX_ENV=dev
else
  [ -f priv/static/cache_manifest.json ] || { sleep 5; exit 1; }
  export MIX_ENV=prod PHX_SERVER=true
fi
exec mix phx.server
SERVEEOF
  chmod +x "${project_path}/.ddev/phoenix-serve.sh" ;
  echo production > "${project_path}/.ddev/phoenix-mode" ;
  echo "${views}" > "${project_path}/.ddev/phoenix-views" ;
}

# The app's settings, read by its server and by every mix command (.ddev/phoenix-env, kept from an
# earlier build): the project's database, the project's address, a secret of its own, and the mail
# catcher of the project.
function phoenix_write_env() {
  local project_path="$1" secret ;
  [ -f "${project_path}/.ddev/phoenix-env" ] && return 0 ;
  secret="$(python3 -c 'import secrets; print(secrets.token_urlsafe(64))')" || return 1 ;
  ( umask 077 ; cat > "${project_path}/.ddev/phoenix-env" <<ENVEOF
DATABASE_URL=ecto://db:db@db/db
SECRET_KEY_BASE=${secret}
PHX_HOST=${PROJECT_NAME}.ddev.site
PORT=${PHOENIX_PORT}
SMTP_RELAY=127.0.0.1
SMTP_PORT=1025
ENVEOF
  ) ;
}

# A command in a folder of the web container, with stdin closed: an open stdin pipe keeps some tools
# waiting for input when a builder runs in the background.
function phoenix_exec_in() {
  local dir="$1" ; shift ;
  ddev exec -d "${dir}" "$*" < /dev/null ;
}

# A command in the app, with its settings and the MIX_ENV of the mode it is served in.
function phoenix_in_app() {
  phoenix_exec_in "${PHOENIX_SITE}" "set -a; . /var/www/html/.ddev/phoenix-env; set +a; export MIX_ENV=$(phoenix_mix_env); $*" ;
}

# mix in the app.
function phoenix_mix() {
  phoenix_in_app "mix $*" ;
}

# The releases the app has: Phoenix, and Elixir.
function phoenix_version() {
  ddev exec -d "${PHOENIX_SITE}" "mix run --no-start --no-compile -e 'IO.puts(Application.spec(:phoenix, :vsn))' 2>/dev/null" < /dev/null 2>/dev/null | tr -d '\r' | tail -1 ;
}
function phoenix_elixir_version() {
  ddev exec "elixir --short-version" < /dev/null 2>/dev/null | tr -d '\r' | tail -1 ;
}

# Stop the app's server, and wait until its port is free.
function phoenix_stop_server() {
  ddev exec "supervisorctl stop webextradaemons:phoenix" < /dev/null > /dev/null 2>&1 ;
  ddev exec "for i in \$(seq 1 20); do fuser ${PHOENIX_PORT}/tcp >/dev/null 2>&1 || exit 0; sleep 1; done; fuser -k -TERM ${PHOENIX_PORT}/tcp >/dev/null 2>&1; sleep 2; fuser -k -KILL ${PHOENIX_PORT}/tcp >/dev/null 2>&1; exit 0" < /dev/null ;
  return 0 ;
}

# Wait until the app's server answers on its own port.
function phoenix_wait() {
  local attempt ;
  for attempt in $(seq 1 150) ; do
    if ddev exec "curl -fsS -o /dev/null http://127.0.0.1:${PHOENIX_PORT}/" < /dev/null > /dev/null 2>&1 ; then
      return 0 ;
    fi
    sleep 2 ;
  done
  echo "The app's server did not start; what it said:" ;
  docker logs --tail 40 "ddev-${PROJECT_NAME}-web" 2>&1 | tail -40 ;
  return 1 ;
}

# Serve the app: "production" compiles it for production and builds and digests its assets;
# "development" compiles it for the development server. The database is migrated first.
function phoenix_serve() {
  local mode="${1:-production}" ;
  phoenix_stop_server ;
  echo "${mode}" > .ddev/phoenix-mode ;
  if [ "${mode}" == 'production' ] ; then
    echo "Compiling the app for production (mix compile, mix assets.deploy)." ;
    phoenix_in_app "mix compile && mix assets.deploy" || { echo "The build of the app failed." ; return 1 ; } ;
  else
    phoenix_in_app "mix compile" || { echo "The app did not compile." ; return 1 ; } ;
  fi
  phoenix_in_app "mix ecto.migrate" || return 1 ;
  ddev exec "supervisorctl start webextradaemons:phoenix" < /dev/null > /dev/null || return 1 ;
  phoenix_wait ;
}

# The settings the generated app reads from its config files: the development server listens on
# every address of the container (the router reaches it from outside) and uses the project's
# database; both modes send mail through SMTP to the mail catcher (gen_smtp added to the app).
function phoenix_patch_config() {
  python3 - "$1" <<'PYEOF'
import re, sys
site = sys.argv[1]

dev = open(site + '/config/dev.exs').read()
dev = dev.replace('username: "postgres"', 'username: "db"').replace('password: "postgres"', 'password: "db"')
dev = dev.replace('hostname: "localhost"', 'hostname: "db"').replace('database: "site_dev"', 'database: "db"')
dev = dev.replace('http: [ip: {127, 0, 0, 1}', 'http: [ip: {0, 0, 0, 0}')
open(site + '/config/dev.exs', 'w').write(dev)

mix = open(site + '/mix.exs').read()
if ':gen_smtp' not in mix:
    mix = re.sub(r'(defp deps do\s*\[\s*\n)', r'\1      {:gen_smtp, "~> 1.3"},\n', mix, count=1)
    open(site + '/mix.exs', 'w').write(mix)

runtime = open(site + '/config/runtime.exs').read()
if 'SMTP_RELAY' not in runtime:
    runtime += '''
# Added by the Phoenix builder of the workspace: the mail of the app goes to the mail catcher of the
# project, in every mode but the tests.
if config_env() != :test and System.get_env("SMTP_RELAY") do
  config :site, Site.Mailer,
    adapter: Swoosh.Adapters.SMTP,
    relay: System.get_env("SMTP_RELAY"),
    port: String.to_integer(System.get_env("SMTP_PORT") || "1025"),
    ssl: false,
    tls: :never,
    auth: :never,
    retries: 1

  config :swoosh, local: false
end
'''
    open(site + '/config/runtime.exs', 'w').write(runtime)
PYEOF
}

# The routes the generators print: the list of records, for signed-in accounts; and the step pack's
# page that fails.
function phoenix_add_routes() {
  local site="$1" views="$2" routes ;
  if [ "${views}" == 'live' ] ; then
    routes='      live "/products", ProductLive.Index, :index\n      live "/products/new", ProductLive.Form, :new\n      live "/products/:id", ProductLive.Show, :show\n      live "/products/:id/edit", ProductLive.Form, :edit\n' ;
  else
    routes='    resources "/products", ProductController\n' ;
  fi
  python3 - "${site}/lib/site_web/router.ex" "${views}" "${routes}" <<'PYEOF'
import re, sys
path, views, routes = sys.argv[1], sys.argv[2], sys.argv[3].replace('\\n', '\n')
src = open(path).read()
if 'WebshipFailingController' not in src:
    src = src.replace('    get "/", PageController, :home\n', '    get "/", PageController, :home\n    get "/failing", WebshipFailingController, :show\n', 1)
if '"/products' not in src:
    if views == 'live':
        anchor = re.search(r'live_session :require_authenticated_user,[^\n]*\n(?:[^\n]*\n)*?\s*live "/users/settings", UserLive\.Settings, :edit\n', src)
    else:
        anchor = re.search(r'pipe_through \[:browser, :require_authenticated_user\]\n(?:[^\n]*\n)*?\s*get "/users/settings", UserSettingsController, :edit\n', src)
    if not anchor:
        sys.exit('The router has no block of the signed-in pages to add the routes of the list to.')
    src = src[:anchor.end()] + '\n' + routes + src[anchor.end():]
open(path, 'w').write(src)
PYEOF
}

# Make the app in site/ with the official installer and the official generators, and add the step
# pack's page that fails and the script of the accounts. The installer fetches the packages.
function phoenix_make() {
  local views="$1" ;
  local gen_auth="--live" gen_list="phx.gen.live" ;
  if [ "${views}" == 'controller' ] ; then gen_auth="--no-live" ; gen_list="phx.gen.html" ; fi
  if [ ! -f "${PHOENIX_ACCOUNTS_SCRIPT}" ] || [ ! -f "${PHOENIX_FAILING_CONTROLLER}" ] ; then
    echo "The plugin's files of the test app are missing in ${WORKSPACE_SCRIPTS}/plugins/phoenix/ (install the plugin again)." ;
    return 1 ;
  fi
  echo "Making the app with the official installer (mix phx.new) and generators (${views} pages). This takes a few minutes." ;
  phoenix_exec_in /var/www/html "mix phx.new site --install" || { echo "The official installer could not make the app." ; return 1 ; } ;
  phoenix_patch_config site || return 1 ;
  # The mail library the settings above added.
  phoenix_exec_in "${PHOENIX_SITE}" "mix deps.get" || return 1 ;
  # The password hashing library the authentication added.
  phoenix_exec_in "${PHOENIX_SITE}" "mix phx.gen.auth Accounts User users ${gen_auth} && mix deps.get" || return 1 ;
  phoenix_exec_in "${PHOENIX_SITE}" "mix ${gen_list} Catalog Product products name:string description:text price:decimal" || return 1 ;
  cp "${PHOENIX_FAILING_CONTROLLER}" site/lib/site_web/controllers/ || return 1 ;
  cp "${PHOENIX_ACCOUNTS_SCRIPT}" site/priv/repo/ || return 1 ;
  phoenix_add_routes site "${views}" || return 1 ;
  phoenix_exec_in "${PHOENIX_SITE}" "mix deps.get && mix assets.setup" ;
}

# Build a Phoenix app from nothing: the container, the app, and with --install compiled, migrated and
# served (with its accounts when asked for).
function phoenix_build() {
  trim_project_name ;
  local views="${VIEWS:-live}" ;
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  # A generic web server with a PostgreSQL database: the app's own server answers.
  ddev config --project-type=generic --webserver-type=generic --docroot="" --project-name=${PROJECT_NAME} \
    --database=postgres:17 --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  phoenix_write_ddev_config "${project_path}" "${views}" || exit 1 ;
  phoenix_write_env "${project_path}" || exit 1 ;
  ddev_up start -y || exit 1 ;

  phoenix_make "${views}" || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    if [ "${DEVELOPMENT}" == 'yes' ] ; then
      phoenix_serve development || exit 1 ;
    else
      phoenix_serve production || exit 1 ;
    fi
    if [ "${ADD_USERS}" == 'yes' ] ; then
      set_phoenix_users ;
      add_phoenix_users || exit 1 ;
      cd "${project_path}" || exit 1 ;
    fi
    echo "${doc_name} ${PROJECT_NAME} has been built and is served ($(phoenix_mode)): Phoenix $(phoenix_version) on Elixir $(phoenix_elixir_version) (${views} pages)." ;
    echo "Go to https://${PROJECT_NAME}.ddev.site (mail: https://${PROJECT_NAME}.ddev.site:8026)" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready to build: Phoenix $(phoenix_version) on Elixir $(phoenix_elixir_version) (${views} pages)." ;
    echo "Build and serve it with: bash cmd-tools-phoenix-mix.sh ${PROJECT_NAME} --build   (or build with --install)" ;
  fi

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The accounts as the script of the accounts reads them: a JSON list of { email }.
function phoenix_accounts_json() {
  local user list="" m ;
  for user in "${users[@]}" ; do
    m="user_${user}_mail";
    list="${list:+${list},}{\"email\":\"${!m}\"}" ;
  done
  echo "[${list}]" ;
}

# Run the script of the accounts in the app (mix run), in a mode: write, remove or list.
function phoenix_accounts() {
  local mode="$1" password="${2:-}" ;
  if [ ! -f site/priv/repo/webship_accounts.exs ] ; then
    cp "${PHOENIX_ACCOUNTS_SCRIPT}" site/priv/repo/ 2>/dev/null || { echo "The app has no script of the accounts; build it again." ; return 1 ; } ;
  fi
  phoenix_in_app "WEBSHIP_ACCOUNTS='$(phoenix_accounts_json)' WEBSHIP_ACCOUNTS_MODE=${mode} ACCOUNT_PASSWORD='${password}' mix run priv/repo/webship_accounts.exs" ;
}

# Write the default accounts into the app: each confirmed, with its password; an account that is there
# already gets its password back. The app must be built first.
function add_phoenix_users() {
  phoenix_enter_project || return 1 ;
  local user m p ;
  for user in "${users[@]}" ; do
    m="user_${user}_mail"; p="user_${user}_password";
    echo " ---------------------------------------------------------------- ";
    echo "          Email: ${!m}";
    echo "  User password: ${!p}";
    echo " ================================================================= ";
  done
  local first="${users[0]}" ; p="user_${first}_password" ;
  phoenix_accounts write "${!p}" ;
  local rc=$? ;
  cd ${WORKSPACE_ROOT}/${doc_name};
  return ${rc} ;
}

# Remove the default accounts from the app (the same script, told to remove them).
function cancel_phoenix_users() {
  phoenix_enter_project || return 1 ;
  phoenix_accounts remove ;
  local rc=$? ;
  cd ${WORKSPACE_ROOT}/${doc_name};
  return ${rc} ;
}

# What cmd-tools-phoenix-mix.sh does: the first of --run, --build, --dev, --restart, --add-users,
# --cancel-users that was asked for; with none of them, what the app is.
function phoenix_mix_tool() {
  trim_project_name ;
  phoenix_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    ddev start -y < /dev/null || exit 1 ;
  fi

  local views ; views="$(phoenix_views)" ;
  if [ ! "${RUN}" == '_none_' ] ; then
    # Unquoted on purpose: --run "phx.routes" is a task and its arguments.
    phoenix_mix ${RUN} ;
    exit $? ;
  fi

  if [ "${BUILD}" == 'yes' ] ; then
    phoenix_serve production || exit 1 ;
    echo "Phoenix $(phoenix_version): compiled for production and served at https://${PROJECT_NAME}.ddev.site" ;
  elif [ "${DEV}" == 'yes' ] ; then
    phoenix_serve development || exit 1 ;
    echo "Phoenix $(phoenix_version): the development server answers at https://${PROJECT_NAME}.ddev.site" ;
  elif [ "${RESTART}" == 'yes' ] ; then
    phoenix_stop_server ;
    ddev exec "supervisorctl start webextradaemons:phoenix" < /dev/null > /dev/null || exit 1 ;
    phoenix_wait || exit 1 ;
    echo "Phoenix $(phoenix_version): served again ($(phoenix_mode)) at https://${PROJECT_NAME}.ddev.site" ;
  elif [ "${ADD_USERS}" == 'yes' ] ; then
    set_phoenix_users ;
    add_phoenix_users || exit 1 ;
  elif [ "${CANCEL_USERS}" == 'yes' ] ; then
    set_phoenix_users ;
    cancel_phoenix_users || exit 1 ;
  else
    echo "${doc_name}/${PROJECT_NAME}: Phoenix $(phoenix_version) on Elixir $(phoenix_elixir_version) (${views} pages) at https://${PROJECT_NAME}.ddev.site" ;
    echo "" ;
    echo "Served: $(phoenix_mode)$(ddev exec "curl -fsS -o /dev/null http://127.0.0.1:${PHOENIX_PORT}/" < /dev/null > /dev/null 2>&1 && echo ', answering' || echo ', not answering: serve it again with --restart')" ;
    echo "Mail: https://${PROJECT_NAME}.ddev.site:8026" ;
    echo "Accounts:" ;
    set_phoenix_users ;
    phoenix_accounts list | sed 's/^/  /' ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of a Phoenix project. The core's testing_configure calls this in
# the project folder once webship-js is scaffolded and before the dependencies are installed; for a
# project that is not Phoenix it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own,
# adds the tags (the pack's assertions that must fail, the development server's scenarios and the
# scenarios of the other kind of page stay out of a normal run), the session settings, the mailbox,
# and the users registry; then it writes a first feature when the project has none of its own. Every
# part is skipped when it is already there, so a second run adds what the first missed and never
# resets a suite. The suite is the project's (its package.json, cucumber.js and tests/ are next to
# site/, not in it).
function testing_configure_phoenix() {
  local project_path="$1";
  phoenix_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Phoenix: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Phoenix step pack (${PHOENIX_STEPS_PACKAGE} ${PHOENIX_STEPS_VERSION}).";
  local views ; views="$(phoenix_views "${project_path}")" ;
  local other='@controller' ;
  if [ "${views}" == 'controller' ] ; then other='@live' ; fi
  local host ; host="$(basename "${project_path}").ddev.site" ;
  set_phoenix_users ;
  local registry="" user m p ;
  for user in "${users[@]}" ; do
    m="user_${user}_mail"; p="user_${user}_password";
    registry="${registry}${user}|${!m}|${!p}"$'\n' ;
  done

  python3 - "${project_path}" "${PHOENIX_STEPS_PACKAGE}" "${PHOENIX_STEPS_VERSION}" 'PHOENIX' "${registry}" "${other}" "${host}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, prefix, registry, other, host = sys.argv[1:8]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=4) + '\n')
    print('  package.json: %s %s' % (pack, version))

# cucumber.js: the pack's step definitions after webship-js's own, the tags, the session settings,
# the mailbox and the users registry.
cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    line = "'node_modules/%s/tests/step-definitions/**/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + line + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  cucumber.js: the step definitions of %s' % pack)

if not re.search(r"^[ \t]*tags:", src, re.M):
    default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
    if default:
        pad = default.group(1) + '  '
        block = [
            pad + "// The pack's assertions that must fail, the development server's scenarios and the scenarios of the",
            pad + "// other kind of page (%s) are no part of a normal run." % other,
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail and not @development and not %s'," % other,
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  cucumber.js: the tags of a normal run')

rows = [r.split('|') for r in registry.splitlines() if r.strip()]
world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the users registry to.")
pad = world.group(1) + '  '
additions = []
if not re.search(r"^[ \t]*session:[ \t]*\{", src, re.M):
    additions += [
        pad + "// The app's login page, the address its logout link sends to, a page only a signed-in account may",
        pad + "// open, and the name of its session cookie.",
        pad + "session: { loginPath: '/users/log-in', logoutPath: '/users/log-out', homePath: '/products', cookieName: '_site_key' },",
    ]
    print('  cucumber.js: the session settings')
if not re.search(r"^[ \t]*mailUrl:", src, re.M):
    additions += [
        pad + "// The mail catcher of the project, where the login links the app sends by email are read.",
        pad + "mailUrl: process.env.MAIL_URL || 'https://%s:8026'," % host,
    ]
    print('  cucumber.js: the mailbox')
if rows and not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    additions += [
        pad + "// The users registry: a handle a scenario reads, mapped to an account of this app (the default",
        pad + "// accounts: cmd-tools-phoenix-mix.sh --add-users). The app logs in by email. Override one with",
        pad + "// %s_<HANDLE>_USERNAME and %s_<HANDLE>_PASSWORD." % (prefix, prefix),
        pad + "users: {",
    ]
    for handle, email, password in rows:
        env = '%s_%s' % (prefix, handle.upper())
        additions.append(pad + "  %s: { username: process.env.%s_USERNAME || '%s', password: process.env.%s_PASSWORD || '%s' }," % (handle, env, email, env, password))
    additions.append(pad + "},")
    print('  cucumber.js: the users registry (%s)' % ', '.join(r[0] for r in rows))
if additions:
    src = src[:world.end()] + '\n' + '\n'.join(additions) + src[world.end():]

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the app yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/phoenix/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the app" ;
  fi

  if [ ! -f "${project_path}/site/priv/static/cache_manifest.json" ] && [ "$(phoenix_mode "${project_path}")" != 'development' ] ; then
    echo "  the app is not compiled for production yet: build it (cmd-tools-phoenix-mix.sh ${PROJECT_NAME} --build) before the suite runs" ;
  fi
}
