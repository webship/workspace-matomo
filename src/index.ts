/**
 * Matomo for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the tool in the sites
 * folders, their functions and argparse under core/scripts/plugins/matomo/ (with the PHP script the builder runs in the
 * web container through Matomo's own front doors, the test pages that carry the tracking code, and the first feature of
 * a site), and its AI items (ai/ in this package) in the folder of their kind.
 *
 * What register() adds: what the assistant is told about Matomo sites.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name: a site is a php project in containers that the plugin claims, and the core's tools call its functions under it. */
export const PLATFORM = 'matomo';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-matomo-project.sh', 'cmd-tools-matomo-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['matomo-site-builder', 'matomo-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['matomo-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['matomo-test'];

/** The prompt the installer places in the AI Prompts folder: a whole launch command for a new session. */
export const PROMPTS = ['matomo-build-and-test'];

/** What the assistant is told about Matomo sites in this workspace. */
export function assistantContext(): string {
  return [
    'Matomo (a plugin, @webship.co/workspace-matomo), the open-source web analytics: a site is built with',
    '`bash cmd-matomo-project.sh <name> --install --add-users --sample-data` from a sites folder (dev, test, sandboxes, demos):',
    'Matomo 6.0.0, the release the plugin pins (its zip\'s digest checked), on the Workspace\'s php stack (Apache, PHP 8.4, MariaDB 11.4),',
    'on DDEV at https://<name>.ddev.site, or with `--runtime docker` or `podman` at the address the runtime gives it.',
    'It is installed by Matomo\'s own web installer (its forms sent from inside the web container) and set to work offline (no marketplace, update check or feed). The builder asks for 1 GB of free memory.',
    '`--install` makes the workspace account Matomo\'s superuser; without it the site is left at Matomo\'s installer.',
    '`--add-users` adds the default accounts: administrator (superuser), editor (write access to the test website) and viewer (view access);',
    '`--sample-data` adds test pages that carry the tracking code at /webship-test/, five visits on each of the seven days before today (through the Tracking API), the goal "Contact page" and the segment "Visits from a campaign", and archives the reports.',
    '`bash cmd-tools-matomo-cli.sh <name>` says what the site is and its counts;',
    '`--sample-data` adds the sample data later, `--archive` archives the reports, `--tidy` puts back what a test run left (privacy settings, extra goals, websites, segments, today\'s visits), `--add-users` gives the default accounts back their passwords and access, `--cancel-users` deletes them (Matomo cannot suspend an account), `--run "<console command>"` runs a command of Matomo\'s console in the web container.',
    'The reports open on yesterday: the sample visits are on the days before today, so a day\'s figures read the same on every build (yesterday: 5 visits, 8 page views, 1 search).',
    '`bash cmd-tools-testing.sh <name>` sets up webship-js with the Matomo step pack; `--run` runs the suite.',
    `For Matomo sites hand over to the agent \`${AGENTS[0]}\`, for testing one to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <site>\``).join(', ')} in ai-commands/ and the prompt ${PROMPTS.map((a) => `\`${a}\``).join(', ')} in ai-prompts/.`,
    'Never run Matomo\'s console or PHP on the host for a project; removing the project removes its database and its files too.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  if (typeof api.addAssistantContext === 'function') api.addAssistantContext(assistantContext);
}
