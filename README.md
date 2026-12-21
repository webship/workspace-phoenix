# @webship.co/workspace-phoenix

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-phoenix) · [GitHub](https://github.com/webship/workspace-phoenix) · [Issues](https://github.com/webship/workspace-phoenix/issues) · [Changelog](https://github.com/webship/workspace-phoenix/blob/1.0.x/CHANGELOG.md) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/phoenix) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Phoenix for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that
makes a real Phoenix app in a container with the official installer (`mix phx.new`) and the official
generators — the authentication (`mix phx.gen.auth`: register, log in with a password or with a link
sent by email, settings, log out) and a list of products (`mix phx.gen.live`, or `mix phx.gen.html`
for pages rendered on each request) — compiled for production and served, with the default accounts on
request; a mix tool; the [Phoenix step pack](https://github.com/webship/phoenix-steps) wired into the
workspace's testing setup; and its AI items — two agents, a skill, a command and two prompts — each
listed in the workspace folder of its kind.

The workspace is container-based (DDEV by default): a Phoenix project is a row like any other, so the
row menus the core draws (start, stop, launch, backup, clone, remove, tests, users) work on it
unchanged.

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`, and runs its app the
way the Phoenix plugin runs its own: a generic container project whose web container serves the app.
Elixir and Erlang/OTP are copied into the web container from the official Elixir image when its image
is built.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-phoenix --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate phoenix --with-needs                         # plugins.phoenix in settings.yml
bash core/scripts/plugins.sh --install phoenix                                       # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure phoenix                                     # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require phoenix --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is
idempotent. `--uninstall` removes what it placed; an AI item you edited stays.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active
workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-phoenix-project.sh`, `cmd-tools-phoenix-mix.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `phoenix-site-builder`, `phoenix-tester` | `ai-agents/` |
| The skill `phoenix-scenarios` | `ai-skills/` |
| The command `/phoenix-test` | `ai-commands/` |
| The prompts `phoenix-build-and-test`, `phoenix-scenarios-for-a-page` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh` and the Users tools this plugin's hooks answer to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate phoenix --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install phoenix
```

Everything the builder runs for an app runs in the app's own container, through the container tool the
workspace already needs: the installer, the generators, `mix`, the build of the assets and the app's
server all run there, with the Elixir of the official image. The plugin asks for no command of its own
on the machine (python3, which the workspace's tools use, makes the app's secret).

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-phoenix-project.sh` | The builder, in the Build list as **Phoenix (the official generators: authentication and a live list)**, installed into every sites folder |
| `commands/cmd-tools-phoenix-mix.sh` | mix for one app: what the app is, a mix task, compiled for production, the development server, a restart, the default accounts |
| `scripts/functions/fun-phoenix.sh` | The bash functions behind both, sourced by bootstrap once installed; the names the core's tools look for (`set_phoenix_users`, `add_phoenix_users`, `cancel_phoenix_users`, `testing_configure_phoenix`) |
| `scripts/args/arg-phoenix.sh`, `arg-phoenix-mix.sh` | Their argparse; the Build form draws the builder's flags from the first |
| `scripts/elixir/webship_accounts.exs`, `webship_failing_controller.ex` | The step pack's script of the accounts (write, remove, list) and its page that fails (`/failing`), the same as `site/` of the step pack, added to the app |
| `testing/site.feature` | The first feature a project gets when testing is set up |
| `ai/agents/phoenix-site-builder.md` | The agent that builds and maintains Phoenix apps with these commands |
| `ai/agents/phoenix-tester.md` | The agent that writes and runs scenarios with the Phoenix step pack |
| `ai/skills/phoenix-scenarios/` | The skill: the step pack's phrases by area, the traps found on real apps, three example features |
| `ai/commands/phoenix-test.md` | The slash command `/phoenix-test <app>`: set up, match every step, run, report |
| `ai/prompts/phoenix-build-and-test.md`, `phoenix-scenarios-for-a-page.md` | Two prompts: whole launch commands for a new session |
| `src/index.ts` | `register(api)`: what the assistant is told about Phoenix here |
| `features/phoenix.feature` | Scenarios for the dashboard's own browser suite |

The `workspacePlugin` block in `package.json` is the manifest the installer reads.

## What is different from a platform with a project type

DDEV has no project type for Phoenix. The plugin keeps the shape of the reference and changes only
this:

| | WordPress (the reference) | Phoenix |
| --- | --- | --- |
| Project | `--project-type=wordpress` | `--project-type=generic --webserver-type=generic --docroot=""` with a PostgreSQL database (`postgres:17`, the installer's default): the router sends the project's address to the app's server on port 4000, which the web container runs as a daemon (`MIX_ENV=prod`, or the development server); the web and database containers are capped at 1 GB each |
| Language | PHP of the web image | Elixir and Erlang/OTP copied from the official Elixir image (`.ddev/web-build/Dockerfile.phoenix`), with Hex, rebar and the installer; the C tools the password hashing library compiles with |
| Layout | The site at the project root | The app in `site/`, the testing stack at the top of the project: the app's own files stay apart |
| Recognised by | The DDEV project type | Its claim, `.ddev/config.phoenix.yaml` (the daemon and the port), and `.ddev/phoenix-views` (`live` or `controller`) |
| Getting the code | `wp core download` | `mix phx.new`, then `mix phx.gen.auth` and `mix phx.gen.live` (or `phx.gen.html`), with the step pack's page that fails and script of the accounts |
| Install | `wp core install` | `mix compile`, `mix assets.deploy`, `mix ecto.migrate`, then `mix phx.server` |
| Settings | `wp-config.php` | `.ddev/phoenix-env` (the database, the project's address, a secret of its own, the mail catcher), readable by its owner only |
| Mail | The mail catcher | The same: the builder points the app's mailer at it (SMTP), so the login links are read at `https://<name>.ddev.site:8026` |
| Accounts | WP-CLI | `mix run priv/repo/webship_accounts.exs`, the step pack's script |

## Users and roles

The accounts the plugin makes on a site, the ones a scenario signs in as, each with its role in Phoenix.

| User | Role in Phoenix | What they can do |
| --- | --- | --- |
| `administrator` | none: the generated authentication has no roles | Everything the app offers |
| `editor` | none, as the other one | Everything the app offers |

The app signs in by email; the addresses, the password and how to add or remove them are under [The default accounts](#the-default-accounts).

## The commands

Run them from a sites folder. `--help` is safe on both.

### Build an app

```bash
cd ~/workspace/dev
bash cmd-phoenix-project.sh myapp --install --add-users
```

| Flag | What it does |
| --- | --- |
| `--views <x>` | `live` (the default): the login, the registration, the settings and the list of products are live pages over a socket. `controller`: the same pages rendered on each request |
| `--install` | Compile the app for production, migrate its database and serve it |
| `--add-users` | With `--install`: add the default accounts |
| `--development` | With `--install`: serve the development server instead of the production build |
| `--launch` | Open the app when it is ready |

The app answers at `https://myapp.ddev.site`, its mail at `https://myapp.ddev.site:8026`. The build runs
`ddev config --project-type=generic --database=postgres:17`, builds the web image with Elixir (a few
minutes the first time), makes the app in `site/` and with `--install` compiles, migrates and serves
it. The development server listens on every address of its container, so the router reaches it. A
project of the same name is deleted first.

### Work on an app

```bash
bash cmd-tools-phoenix-mix.sh myapp                            # releases, pages, address, how it is served, accounts
bash cmd-tools-phoenix-mix.sh myapp --run "phx.routes"         # a mix task, with its arguments, in the mode it is served in
bash cmd-tools-phoenix-mix.sh myapp --build                    # compiled for production, migrated and served
bash cmd-tools-phoenix-mix.sh myapp --dev                      # the development server instead
bash cmd-tools-phoenix-mix.sh myapp --restart                  # served again, as it was served
bash cmd-tools-phoenix-mix.sh myapp --add-users                # the default accounts
bash cmd-tools-phoenix-mix.sh myapp --cancel-users             # remove them
```

### The default accounts

| Handle in the tests | Email | What it may do |
| --- | --- | --- |
| `administrator` | `administrator@example.com` | everything (the generated authentication has no roles) |
| `editor` | `editor@example.com` | everything, as the other one |

The app logs in by email. Each account is confirmed and has the password of the workspace's other
default lists. They are for local apps and for tests.

The project carries the plugin's claim (`.ddev/config.phoenix.yaml`), so the core's Tests and Users
menus of its row give it these accounts, and `bash cmd-tools-add-users.sh <name> phoenix` adds them
from the command line. The mix tool does the same: `bash cmd-tools-phoenix-mix.sh <name> --add-users`
adds them (an account that is there already gets its password back),
`bash cmd-tools-phoenix-mix.sh <name> --cancel-users` removes them, and
`bash cmd-tools-phoenix-mix.sh <name>` lists the accounts of the app.

### Test an app

```bash
bash cmd-tools-testing.sh myapp                 # webship-js, the step pack, the users registry, a first feature
bash cmd-tools-testing.sh myapp --run           # run the suite in the container
bash cmd-tools-testing.sh myapp --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For a Phoenix project it also adds
`@webship-js/phoenix-steps` to `package.json`, lists its step definitions in `cucumber.js` after
webship-js's own, writes the tags of a normal run (the pack's assertions that must fail, the
development server's scenarios and the scenarios of the other kind of page stay out), the session
settings, the mailbox, the users registry (the handles above, overridable with
`PHOENIX_<HANDLE>_USERNAME` and `PHOENIX_<HANDLE>_PASSWORD`), and places `tests/features/site.feature`
when the project has none. The testing stack lives at the top of the project, beside `site/`. Run it
again and it adds what is missing and keeps what you changed.

`tests/features/site.feature` passes on an app built with `--install --add-users`, on either kind of
pages:

```gherkin
Scenario: A visitor who opens the list of products is sent to the login form
  Given I open "/"
  Then the page "/products" should ask for a login
  And I should see the login form
  And I should not be logged in

Scenario: The product form shows the error of each field, as a production build
  Given I am a logged in user with the "administrator" user
  When I open "/products/new"
  And I send the form with "Save Product"
  Then the field "Name" should show the error "can't be blank"
  And the app should be served as a production build
  And every form of the page should carry a security token
```

The features of the step pack run on it as they are: the app and the accounts are the same as the
pack's own build.

## The AI items

| Item | Kind | What it does |
| --- | --- | --- |
| `phoenix-site-builder` | agent | Builds, maintains and removes Phoenix apps with the builder, the mix tool and the workspace's own tools; containers only |
| `phoenix-tester` | agent | Writes and runs scenarios with the step pack: the Playwright MCP browser first, then the scenario; never an account created by a suite, never a platform name in a step phrase |
| `phoenix-scenarios` | skill | The step pack's phrases by area, the traps found on real apps, three example features that pass on the generated app |
| `/phoenix-test <app>` | command | Set the testing stack up when missing, match every step, run the suite (or a feature, or a tag), report |
| `phoenix-build-and-test` | prompt | A new session that builds an app and runs its first feature |
| `phoenix-scenarios-for-a-page` | prompt | A new session that writes and runs the scenarios of one page: ready, forms and their errors, messages, records, the login |

Every phrase an item shows is a phrase of the step pack or of webship-js
(`tests/fixtures/step-definitions.txt`, read from the pack at the version the builder pins), and every
command and flag it names exists: the tests check both.

## Develop it

```bash
npm install
npm run lint && npm test         # the manifest, the commands, the functions, the items, the test app's files
git ls-files -z '*.sh' | xargs -0 -n1 bash -n
```

The plugin is TypeScript throughout. `scripts/elixir/` carries the files of `site/` of the step pack,
which the builder copies into the app: change them there first, then here.

Prove it in a throwaway workspace before a release: `webship-workspace init`, then require the plugin
from its packed tarball, activate and install it with `--with-needs`; check that Settings lists it, the
Build list of `dev` offers the builder, and each AI folder lists its items; build one real app with
`--install --add-users`, run `cmd-tools-testing.sh <name>` and its first feature; then uninstall and
check that nothing is left behind.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json` and `i18n/fr.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic or French the plugin's menus, pages and settings labels are in that language; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.
