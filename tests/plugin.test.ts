import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';

import { register, assistantContext, PLATFORM, COMMANDS, AGENTS } from '../src/index';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const manifest = JSON.parse(read('package.json')).workspacePlugin;

test('the manifest names the platform, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  const files: string[] = JSON.parse(read('package.json')).files;
  for (const f of named) assert.ok(files.includes(f.split('/')[0]), `${f} is published with the package`);
});

test('every command finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/phoenix\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(read('scripts/functions/fun-phoenix.sh'), new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-phoenix-project.sh'), /^# workspace-name: Phoenix/m, 'the builder carries the name the Build list shows');
  assert.doesNotMatch(read('commands/cmd-tools-phoenix-mix.sh'), /^# workspace-name:/m, 'a tool is not a builder');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

test('--help of each command only prints: argparse stops before the command does anything', () => {
  // The args files hold the whole parser: with --help it prints and exits before any function runs.
  for (const f of manifest.scripts.args) {
    const src = read(f);
    assert.match(src, /^argparse "\$@" <<ARGEOF \|\| exit 1$/m, `${f} is the core's argparse`);
    assert.doesNotMatch(src, /\b(ddev|docker|rm|curl)\b/, `${f} runs nothing`);
  }
});

test('the functions carry the names the core\'s tools look for, and build the app the documented way', () => {
  const src = read('scripts/functions/fun-phoenix.sh');
  for (const fn of ['set_phoenix_users', 'add_phoenix_users', 'cancel_phoenix_users', 'testing_configure_phoenix', 'phoenix_build', 'phoenix_mix_tool']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined`);
  }
  assert.doesNotMatch(src, /^function build_phoenix\(\)/m, 'the core\'s own example function is not redefined');
  assert.match(src, /--project-type=generic --webserver-type=generic --docroot=""/, 'a generic project: the app\'s own server answers');
  assert.match(src, /--database=postgres:17/, 'the database of the project is PostgreSQL, the installer\'s default');
  assert.match(src, /--nodejs-version=\$\(ddev_nodejs_version\)/, 'the build runs the Node.js of the workspace rule');
  assert.match(src, /COPY --from=\$\{PHOENIX_ELIXIR_IMAGE\} \/usr\/local\/lib\/elixir/, 'Elixir comes from the official image');
  assert.match(src, /mix archive\.install hex phx_new \$\{PHOENIX_NEW_VERSION\} --force/, 'the installer at the release the pack was proven on');
  assert.match(src, /mix phx\.new site --install/, 'the app made with the official installer');
  assert.match(src, /mix phx\.gen\.auth Accounts User users \$\{gen_auth\}/, 'the authentication made with the official generator');
  assert.match(src, /gen_auth="--no-live" ; gen_list="phx\.gen\.html"/, '--views controller makes pages rendered on each request');
  assert.match(src, /Catalog Product products name:string description:text price:decimal/, 'the list of records');
  assert.match(src, /mix compile && mix assets\.deploy/, 'production: compiled, the assets built and digested');
  assert.match(src, /mix ecto\.migrate/, 'the database is migrated');
  assert.match(src, /mix run priv\/repo\/webship_accounts\.exs/, 'the accounts are written by the step pack\'s script');
  assert.match(src, /http: \[ip: \{0, 0, 0, 0\}/, 'the development server answers from outside its container');
  assert.match(src, /Swoosh\.Adapters\.SMTP/, 'the mail goes to the mail catcher');
  assert.match(src, /web:\n\s+mem_limit: 1g\n\s+db:\n\s+mem_limit: 1g/, 'the web and database containers are capped');
  assert.match(src, /web_extra_daemons:/, 'the app is served by the web container');
  assert.match(src, /exec mix phx\.server/, 'the app is served by its own server');
  assert.match(src, /fuser -k -TERM \$\{PHOENIX_PORT\}\/tcp/, 'a server that keeps the port is stopped by its port, never by a pattern');
  assert.match(src, /umask 077/, 'the settings, with the secret, are the owner\'s only');
  assert.doesNotMatch(src, /pkill|pgrep|killall/, 'no process is stopped by a pattern');
  assert.doesNotMatch(src, /ddev stop -y/, 'ddev stop takes no -y');
  assert.match(src, /< \/dev\/null/, 'a command in the container gets no open stdin');
});

test('the args offer the documented options', () => {
  const args = read('scripts/args/arg-phoenix.sh');
  for (const flag of ['--install', '--add-users', '--views', '--development', '--launch']) assert.ok(args.includes(`'${flag}'`), `the builder takes ${flag}`);
  assert.match(args, /choices=\['live', 'controller'\]/, '--views live|controller');
  const cli = read('scripts/args/arg-phoenix-mix.sh');
  for (const flag of ['--run', '--build', '--dev', '--restart', '--add-users', '--cancel-users']) assert.ok(cli.includes(`'${flag}'`), `the mix tool takes ${flag}`);
});

test('each agent is a definition the AI Agents folder can list: named after its file, described, on the fable model', () => {
  for (const f of manifest.ai.agents) {
    const src = read(f);
    const head = src.split('\n---\n')[0];
    assert.match(head, /^---\n/, `${f} opens with frontmatter`);
    assert.match(head, new RegExp(`^name: ${path.basename(f, '.md')}$`, 'm'));
    assert.match(head, /^description: .{80,}$/m, `${f} says when to use it`);
    assert.match(head, /^model: fable$/m);
    assert.match(head, /^tools:\n(  - \S+\n?)+/m);
    assert.match(src, /cmd-tools-testing\.sh|cmd-phoenix-project\.sh/, `${f} names the plugin's commands`);
  }
  const tester = read('ai/agents/phoenix-tester.md');
  assert.match(tester, /Never create an account in a suite/);
  assert.match(tester, /No platform name in a step phrase/);
  assert.match(tester, /Playwright MCP browser first/);
});

test('register() adds the assistant context and nothing else', () => {
  const calls: string[] = [];
  const api: any = { name: 'phoenix', addAssistantContext: (fn: () => string) => calls.push(fn()) };
  register(api);
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(calls[0], assistantContext());
  for (const c of COMMANDS) assert.ok(calls[0].includes(c), `the assistant hears of ${c}`);
  assert.match(calls[0], /container/, 'it says the app runs in a container');
});

test('the README says what the plugin ships, what it needs, and how to manage the accounts of a project the Users menu does not know', () => {
  const readme = read('README.md');
  for (const c of COMMANDS) assert.ok(readme.includes(c), `the README names ${c}`);
  assert.match(readme, /container-based \(DDEV by default\)/);
  assert.doesNotMatch(readme, /DDEV-only/i);
  assert.match(readme, /cmd-tools-phoenix-mix\.sh <name> --add-users/, 'the accounts of a generic project are managed with the mix tool');
  assert.doesNotMatch(readme, /\/home\/(?!YOUR_USER)[a-z]/, 'no personal path');
});
