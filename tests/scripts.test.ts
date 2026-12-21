import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-phoenix.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/**
 * A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled.
 * A Phoenix project has .ddev/config.phoenix.yaml and says which pages it has in .ddev/phoenix-views.
 */
function project(kind: 'live' | 'controller' | 'drupal') {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'phoenix-plugin-'));
  const dir = path.join(root, 'dev', 'app1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.mkdirSync(path.join(dir, 'site', 'priv', 'repo'), { recursive: true });
  if (kind === 'drupal') {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), 'name: app1\ntype: drupal11\ndocroot: web\n');
  } else {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), 'name: app1\ntype: generic\ndocroot: ""\n');
    fs.writeFileSync(path.join(dir, '.ddev', 'config.phoenix.yaml'), 'web_extra_daemons: []\n');
    fs.writeFileSync(path.join(dir, '.ddev', 'phoenix-views'), `${kind}\n`);
  }
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'app1', devDependencies: { 'webship-js': '^2.0.21' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  fs.mkdirSync(path.join(scripts, 'plugins', 'phoenix'), { recursive: true });
  for (const f of ['testing/site.feature', 'scripts/elixir/webship_accounts.exs', 'scripts/elixir/webship_failing_controller.ex']) {
    fs.copyFileSync(path.join(PKG, f), path.join(scripts, 'plugins', 'phoenix', path.basename(f)));
  }
  return { root, dir, scripts };
}

/** Run bash with the plugin's functions sourced and `ddev` replaced by a recorder. */
function bash(script: string, env: Record<string, string> = {}) {
  const fake = 'ddev() { echo "ddev $*" >> "${DDEV_LOG:-/dev/null}" ; return 0 ; }';
  return spawnSync('bash', ['-c', `${fake}\nsource ${FUNCTIONS}\nPHOENIX_ACCOUNTS_SCRIPT="\${WORKSPACE_SCRIPTS}/plugins/phoenix/webship_accounts.exs"\nPHOENIX_FAILING_CONTROLLER="\${WORKSPACE_SCRIPTS}/plugins/phoenix/webship_failing_controller.ex"\n${script}`],
    { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('the default accounts are two, by email, with the workspace password', () => {
  const r = bash('set_phoenix_users ; for u in "${users[@]}" ; do n="user_${u}_name" ; m="user_${u}_mail" ; p="user_${u}_password" ; echo "${!n}|${!m}|${!p}" ; done');
  assert.strictEqual(r.status, 0, r.stderr);
  assert.deepStrictEqual(r.stdout.trim().split('\n'), [
    'administrator|administrator@example.com|dD.123123ddd',
    'editor|editor@example.com|dD.123123ddd',
  ]);
});

test('the accounts are written and removed by the step pack\'s script, with the MIX_ENV the app is served in', () => {
  const p = project('live');
  const log = path.join(p.root, 'ddev.log');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'app1', DDEV_LOG: log };
  let r = bash('set_phoenix_users ; add_phoenix_users', env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.ok(fs.existsSync(path.join(p.dir, 'site', 'priv', 'repo', 'webship_accounts.exs')), 'the script is put into the app when it lacks it');
  let written = fs.readFileSync(log, 'utf8');
  assert.match(written, /^ddev exec -d \/var\/www\/html\/site set -a; \. \/var\/www\/html\/\.ddev\/phoenix-env; set \+a; export MIX_ENV=prod; WEBSHIP_ACCOUNTS='\[\{"email":"administrator@example\.com"\},\{"email":"editor@example\.com"\}\]' WEBSHIP_ACCOUNTS_MODE=write ACCOUNT_PASSWORD='dD\.123123ddd' mix run priv\/repo\/webship_accounts\.exs$/m);
  fs.writeFileSync(log, '');
  r = bash('set_phoenix_users ; cancel_phoenix_users', env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  written = fs.readFileSync(log, 'utf8');
  assert.match(written, /WEBSHIP_ACCOUNTS_MODE=remove ACCOUNT_PASSWORD='' mix run priv\/repo\/webship_accounts\.exs$/m, 'removing needs no password');
});

test('on the development server the accounts are written with MIX_ENV=dev', () => {
  const p = project('live');
  fs.writeFileSync(path.join(p.dir, '.ddev', 'phoenix-mode'), 'development\n');
  const log = path.join(p.root, 'ddev.log');
  const r = bash('set_phoenix_users ; add_phoenix_users', { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'app1', DDEV_LOG: log });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(fs.readFileSync(log, 'utf8'), /export MIX_ENV=dev; .* mix run priv\/repo\/webship_accounts\.exs$/m);
});

test('a tool asked about a project that is not a Phoenix app says so', () => {
  const p = project('drupal');
  const r = bash('add_phoenix_users', { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'app1' });
  assert.notStrictEqual(r.status, 0);
  assert.match(r.stdout, /dev\/app1 is not a Phoenix project/);
});

test('the container config: Elixir from the official image, the app\'s server behind the router, a memory cap, the settings kept private', () => {
  const p = project('live');
  const r = bash(`phoenix_write_ddev_config ${p.dir} controller && PROJECT_NAME=app1 phoenix_write_env ${p.dir}`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const config = fs.readFileSync(path.join(p.dir, '.ddev', 'config.phoenix.yaml'), 'utf8');
  assert.match(config, /container_port: 4000\n\s+http_port: 80\n\s+https_port: 443/);
  assert.match(config, /command: "bash \/var\/www\/html\/\.ddev\/phoenix-serve\.sh"/);
  assert.match(fs.readFileSync(path.join(p.dir, '.ddev', 'web-build', 'Dockerfile.phoenix'), 'utf8'), /COPY --from=elixir:\d+\.\d+\.\d+-otp-\d+-slim \/usr\/local\/lib\/erlang \/usr\/local\/lib\/erlang/);
  assert.match(fs.readFileSync(path.join(p.dir, '.ddev', 'docker-compose.phoenix-memory.yaml'), 'utf8'), /web:\n\s+mem_limit: 1g\n\s+db:\n\s+mem_limit: 1g/);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, '.ddev', 'phoenix-views'), 'utf8'), 'controller\n');
  const envFile = path.join(p.dir, '.ddev', 'phoenix-env');
  const settings = fs.readFileSync(envFile, 'utf8');
  assert.match(settings, /^DATABASE_URL=ecto:\/\/db:db@db\/db$/m);
  assert.match(settings, /^SECRET_KEY_BASE=[\w-]{64,}$/m);
  assert.match(settings, /^PHX_HOST=app1\.ddev\.site$/m);
  assert.strictEqual(fs.statSync(envFile).mode & 0o077, 0, 'the settings (the secret) are readable by their owner only');
  // A second build keeps the secret.
  bash(`PROJECT_NAME=app1 phoenix_write_env ${p.dir}`, {});
  assert.strictEqual(fs.readFileSync(envFile, 'utf8'), settings);
});

test('the routes of the list and the page that fails are added to the generated router, once', () => {
  const p = project('live');
  const router = path.join(p.dir, 'site', 'lib', 'site_web', 'router.ex');
  fs.mkdirSync(path.dirname(router), { recursive: true });
  const generated = [
    'defmodule SiteWeb.Router do',
    '  scope "/", SiteWeb do',
    '    pipe_through :browser',
    '',
    '    get "/", PageController, :home',
    '  end',
    '',
    '  scope "/", SiteWeb do',
    '    pipe_through [:browser, :require_authenticated_user]',
    '',
    '    live_session :require_authenticated_user,',
    '      on_mount: [{SiteWeb.UserAuth, :require_authenticated}] do',
    '      live "/users/settings", UserLive.Settings, :edit',
    '      live "/users/settings/confirm-email/:token", UserLive.Settings, :confirm_email',
    '    end',
    '  end',
    'end',
    '',
  ].join('\n');
  fs.writeFileSync(router, generated);
  let r = bash(`phoenix_add_routes ${path.join(p.dir, 'site')} live`, {});
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const routed = fs.readFileSync(router, 'utf8');
  assert.match(routed, /get "\/", PageController, :home\n    get "\/failing", WebshipFailingController, :show\n/);
  assert.match(routed, /live "\/users\/settings", UserLive\.Settings, :edit\n\n      live "\/products", ProductLive\.Index, :index\n      live "\/products\/new", ProductLive\.Form, :new\n/);
  r = bash(`phoenix_add_routes ${path.join(p.dir, 'site')} live`, {});
  assert.strictEqual(fs.readFileSync(router, 'utf8'), routed, 'the routes are added once');
});

test('the testing hook wires the pack, the tags, the session settings, the mailbox and the users registry, once', () => {
  const p = project('live');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'app1' };
  let r = bash(`testing_configure_phoenix ${p.dir}`, env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/phoenix-steps'], '^2.0.2');
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(cucumber, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/phoenix-steps\/tests\/step-definitions\/\*\*\/\*\.js',/, 'the pack after webship-js');
  assert.match(cucumber, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail and not @development and not @controller',/, 'live pages leave out the scenarios of pages rendered on each request');
  assert.match(cucumber, /session: \{ loginPath: '\/users\/log-in', logoutPath: '\/users\/log-out', homePath: '\/products', cookieName: '_site_key' \},/);
  assert.match(cucumber, /mailUrl: process\.env\.MAIL_URL \|\| 'https:\/\/app1\.ddev\.site:8026',/);
  assert.match(cucumber, /administrator: \{ username: process\.env\.PHOENIX_ADMINISTRATOR_USERNAME \|\| 'administrator@example\.com', password: process\.env\.PHOENIX_ADMINISTRATOR_PASSWORD \|\| 'dD\.123123ddd' \},/);
  assert.match(cucumber, /editor: \{ username: process\.env\.PHOENIX_EDITOR_USERNAME \|\| 'editor@example\.com'/);
  const loaded = spawnSync(process.execPath, ['-e', `const c = require(${JSON.stringify(path.join(p.dir, 'cucumber.js'))}).default; if (!c.worldParameters.users.editor || c.worldParameters.session.homePath !== '/products' || !c.worldParameters.mailUrl) process.exit(1);`], { encoding: 'utf8' });
  assert.strictEqual(loaded.status, 0, `cucumber.js loads: ${loaded.stderr}`);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'tests', 'features', 'site.feature'), 'utf8'), fs.readFileSync(path.join(PKG, 'testing', 'site.feature'), 'utf8'), 'the first feature');
  assert.match(r.stdout, /not compiled for production yet/);
  // A second run adds nothing.
  r = bash(`testing_configure_phoenix ${p.dir}`, env);
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), cucumber, 'a second run changes nothing');
  assert.doesNotMatch(r.stdout, /package\.json:|cucumber\.js:|site\.feature:/);
});

test('the testing hook leaves out the scenarios of live pages for pages rendered on each request', () => {
  const p = project('controller');
  const r = bash(`testing_configure_phoenix ${p.dir}`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'app1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), /and not @live',/);
});

test('the testing hook leaves a project of another platform alone', () => {
  const p = project('drupal');
  const before = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  const r = bash(`testing_configure_phoenix ${p.dir}`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'app1' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), before);
  assert.strictEqual(r.stdout, '');
});

test('the script of the accounts and the page that fails are the step pack\'s own files', () => {
  const accounts = fs.readFileSync(path.join(PKG, 'scripts', 'elixir', 'webship_accounts.exs'), 'utf8');
  assert.match(accounts, /WEBSHIP_ACCOUNTS_MODE/);
  assert.match(accounts, /Accounts\.register_user\(%\{email: email\}\)/);
  assert.match(accounts, /System\.get_env\("ACCOUNT_PASSWORD"\)/, 'the password comes from the build');
  assert.match(fs.readFileSync(path.join(PKG, 'scripts', 'elixir', 'webship_failing_controller.ex'), 'utf8'), /raise "The test app failed on purpose"/);
});
