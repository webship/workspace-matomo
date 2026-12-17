# @webship.co/workspace-matomo

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-matomo) · [GitHub](https://github.com/webship/workspace-matomo) · [Issues](https://github.com/webship/workspace-matomo/issues) · [Changelog](https://github.com/webship/workspace-matomo/blob/1.0.x/CHANGELOG.md) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/matomo) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Matomo, the open-source web analytics, for the [Webship Workspace](https://github.com/webship/workspace),
container-based (DDEV by default). The plugin brings:

- **a builder**, `cmd-matomo-project.sh`: a real Matomo site, 6.0.0 from the release zip the plugin pins (its digest
  checked), installed by Matomo's own web installer on the Workspace's php stack (Apache, PHP 8.4) and the project's
  own MariaDB, set to work offline, with the workspace account as its superuser, the default accounts, and sample data:
  test pages that carry the tracking code, seven days of visits, a goal and a segment, archived;
- **a tool**, `cmd-tools-matomo-cli.sh`: what a site is and its counts, the default accounts, the sample data, the
  archiving, a clean-up after a test run, and a command of Matomo's console;
- **the step pack** [`@webship-js/matomo-steps`](https://github.com/webship/matomo-steps) wired into the workspace's
  testing setup, with a first feature for a site;
- **AI items** in their folders: two agents, a skill, a command and a prompt.

## Install

From the workspace's root, the same steps as Settings → Plugins:

```bash
bash core/scripts/plugins.sh --require @webship.co/workspace-matomo
bash core/scripts/plugins.sh --activate matomo --with-needs
bash core/scripts/plugins.sh --install matomo --with-needs
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require matomo --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The plugin has nothing to configure.

## What it needs

- A sites folder: one of the `dev`, `test`, `sandboxes` or `demos` plugins. The commands are placed there.
- The AI folders `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`, where its AI items land.
- A container runtime: DDEV (the default), Docker Compose or Podman (`--runtime`). Lando, Docksal and Kubernetes are
  not proven for it yet: asked for one, the builder says so and changes nothing.
- A download of the release zip from github.com with each build (about 30 MB), and memory: the builder asks for 1 GB
  free before it starts (`free -m`).

## Build a site

```bash
cd ~/workspace/sandboxes                      # or dev, test, demos
bash cmd-matomo-project.sh analytics --install --add-users --sample-data
```

The site answers at `https://analytics.ddev.site` (the test pages at `/webship-test/`).

| Flag | What it does |
| --- | --- |
| `--install` | Matomo's own web installer (its forms sent from inside the web container, the newsletters and GeoIP left off), the workspace account its superuser, the website "Webship test site"; then the site works offline (`enable_internet_features = 0`) |
| `--add-users` | With `--install`: the default accounts |
| `--sample-data` | With `--install`: the test pages, the goal "Contact page", the segment "Visits from a campaign", five visits on each of the seven days before today, archived |
| `--release 6.0.0` | Only the release the plugin pins is built |
| `--runtime <runtime>` | `ddev` (the default), `docker` (Docker Compose) or `podman` |
| `--launch` | Open the site when it is ready |

Without `--install` the site is left at Matomo's own installer, for a person to fill in. A project of the same name is
deleted first, with its database and its files.

The builder's site script (`matomo-site.php`, in the project's `matomo/` folder) runs in the web container and works
only through Matomo's own front doors: its web installer, its HTTP API (with a token of the superuser that expires
within the hour) and its Tracking API. The passwords travel on the script's input, never on a command line. The site's
own values (`matomo/env`) are readable by their owner only.

### On Docker Compose and Podman

`--runtime docker` or `--runtime podman` builds through the Workspace's runtime layer: the same php stack and MariaDB,
at the address the runtime gives it (`http://127.0.0.1:<port>`). The project carries the plugin's claim, so its row
offers the runtime's menu and the Tests menu the test users.

### The default accounts

| Account | Access |
| --- | --- |
| `administrator` | Superuser |
| `editor` | Write access to the test website: reports, goals |
| `viewer` | View access to the test website: reports only |

They sign in with the workspace's shared test password. The Tests menu of a site's row offers them, the same as
`bash cmd-tools-add-users.sh analytics matomo` and `bash cmd-tools-cancel-users.sh analytics matomo`. Matomo cannot
suspend an account, so cancelling deletes them; adding makes them again.

### The sample data

Five test pages at `/webship-test/` (`index.html`, `products.html`, `contact.html`, `search.html`, `privacy.html` with
the visitors' opt-out), each with the site's tracking code; the goal "Contact page" (a visit to `contact.html`); the
segment "Visits from a campaign", shared with every user; and the same five visits on each of the seven days before
today, sent through the Tracking API: two direct, one from `blog.example.org`, one from `search.example.com`, one from
the campaign `webship-newsletter`. Yesterday's reports read 5 visits, 8 page views and 1 search on every build, on the
day (UTC) the site is built: the next day, build it again for those figures.

## The tool

```bash
bash cmd-tools-matomo-cli.sh analytics                       # what the site is: release, address, counts
bash cmd-tools-matomo-cli.sh analytics --add-users           # the default accounts, their passwords and access back
bash cmd-tools-matomo-cli.sh analytics --cancel-users        # delete them
bash cmd-tools-matomo-cli.sh analytics --sample-data         # the sample data, when it is not there
bash cmd-tools-matomo-cli.sh analytics --archive             # Matomo's archiving: the reports of the visits so far
bash cmd-tools-matomo-cli.sh analytics --tidy                # put back what a test run left
bash cmd-tools-matomo-cli.sh analytics --run "core:version"  # a command of Matomo's console, in the web container
```

`--tidy` puts back the privacy settings, removes the goals, websites and segments that are not the sample data's and
the visits a test run made today (with Matomo's own GDPR tools), and unblocks an address Matomo blocked after refused
sign-ins (a test run refuses some on purpose).

## Testing a site

```bash
bash cmd-tools-testing.sh analytics                       # webship-js, the step pack, the users registry, a first feature
bash cmd-tools-testing.sh analytics --run
```

The testing setup adds `@webship-js/matomo-steps` to the project, its step definitions to `cucumber.js`, the website
the reports are about (`site`), the address of the test pages (`testPages`), the managing account (`manager`,
`administrator`, which removes what a scenario made), the users registry (`administrator`, `editor`, `viewer`) and
`tests/features/site.feature`. After a run, `--tidy` removes the visits it made to the test pages today.

## AI items

| Kind | Item | What it is for |
| --- | --- | --- |
| Agent | `matomo-site-builder` | Build, look after and remove Matomo sites |
| Agent | `matomo-tester` | Test a site with the step pack: look at the screens first, write scenarios, run, read |
| Skill | `matomo-scenarios` | The pack's phrases by area, the sample data, the traps found on real sites, whole features |
| Command | `/matomo-test <site>` | Set the testing stack up, run the suite, report |
| Prompt | `matomo-build-and-test` | Build a site and prove it with its first feature |

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## Users and roles

The accounts the plugin makes on a site, the ones a scenario signs in as, each with a real role of Matomo (the build makes them with its own tools).

| User | Role in Matomo | What they can do |
| --- | --- | --- |
| `administrator` | Super User | Everything, all websites |
| `editor` | Write access (website) | Reports, goals, annotations |
| `viewer` | View access (website) | Reports only |

Roles as Matomo documents them: https://matomo.org/faq/general/user-roles-in-matomo/

## License

ISC (see `LICENSE`). Matomo itself is GPL-3.0: the plugin downloads Matomo's own release and carries none of it.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
