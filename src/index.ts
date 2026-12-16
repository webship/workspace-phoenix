/**
 * Phoenix for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the CLI tool
 * in the sites folders, their functions, argparse, the first feature and the files of the test app (the
 * script of the accounts and the page that fails) under core/scripts/plugins/phoenix/, and its AI items
 * (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill in AI Skills, the
 * command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn for it: the
 * builder is in the Build list because it is a cmd-*-project.sh, the row menus are the core's, the AI
 * items are listed like any other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the
 * dashboard's own files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name. A Phoenix project has the DDEV project type generic: the plugin knows it by its files. */
export const PLATFORM = 'phoenix';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-phoenix-project.sh', 'cmd-tools-phoenix-mix.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['phoenix-site-builder', 'phoenix-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['phoenix-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['phoenix-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['phoenix-build-and-test', 'phoenix-scenarios-for-a-page'];

/** What the assistant is told about Phoenix in this workspace. */
export function assistantContext(): string {
  return [
    'Phoenix (a plugin, @webship.co/workspace-phoenix): a Phoenix app is built with',
    '`bash cmd-phoenix-project.sh <name> --install --add-users` from a sites folder (dev, test, sandboxes, demos), made with the official installer (mix phx.new)',
    'and the official generators: the authentication (mix phx.gen.auth: register, log in with a password or with a link sent by email, settings, log out) and a list of products;',
    '`--views live` (live pages, the default) or `--views controller` (pages rendered on each request), with its default accounts (administrator@example.com, editor@example.com);',
    '`--development` serves the development server.',
    'It runs in a container like every other project (DDEV project type generic, Elixir and Erlang/OTP from the official Elixir image, the app in site/, PostgreSQL,',
    'served by the web container) at https://<name>.ddev.site, its mail caught at https://<name>.ddev.site:8026.',
    '`bash cmd-tools-phoenix-mix.sh <name>` says what the app is; `--run "<mix task>"` runs mix in it,',
    '`--build` compiles and serves it for production, `--dev` the development server, `--restart`, `--add-users` and `--cancel-users` do what they say.',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the Phoenix step pack; `--run` runs the suite.',
    `For Phoenix work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <app>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never run mix, elixir or node on the host for a project.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
