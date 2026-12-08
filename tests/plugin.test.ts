import test, { after } from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import os from 'os';
import { spawnSync } from 'child_process';

import { assistantContext, PLATFORM, COMMANDS, AGENTS, SKILLS, AI_COMMANDS, PROMPTS } from '../src/index';

// Compiled, this test runs from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const pkg = JSON.parse(read('package.json'));
const manifest = pkg.workspacePlugin;
const FUN = read('scripts/functions/fun-matomo.sh');
const SITE = read('scripts/matomo-site.php');
const FUNCTIONS = path.join(PKG, 'scripts/functions/fun-matomo.sh');
const PAGES = ['index.html', 'products.html', 'contact.html', 'search.html', 'privacy.html'];
const made: string[] = [];

after(() => { for (const d of made) fs.rmSync(d, { recursive: true, force: true }); });

/** A function of the builder's functions file, as written. */
const fn = (name: string) => FUN.slice(FUN.indexOf(`function ${name}()`), FUN.indexOf('\n}\n', FUN.indexOf(`function ${name}()`)) + 2);
/** A folder of its own for a test, removed after. */
const folder = () => { const d = fs.mkdtempSync(path.join(os.tmpdir(), 'matomo-')); made.push(d); return d; };
/** Run bash with the builder's functions sourced. */
const bash = (script: string, cwd: string, env: NodeJS.ProcessEnv = {}) => {
  const r = spawnSync('bash', ['-c', `source "${FUNCTIONS}"\n${script}`], { cwd, encoding: 'utf8', env: { ...process.env, ...env } });
  return { status: r.status, out: (r.stdout || '') + (r.stderr || '') };
};

test('the manifest names the platform, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  for (const f of named) assert.ok(pkg.files.includes(f.split('/')[0]), `${f} is published with the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.ai.skills.map((f: string) => path.basename(f)), SKILLS);
  assert.deepStrictEqual(manifest.ai.commands.map((f: string) => path.basename(f, '.md')), AI_COMMANDS);
  assert.deepStrictEqual(manifest.ai.prompts.map((f: string) => path.basename(f, '.md')), PROMPTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  assert.deepStrictEqual(manifest.typeActions, { matomo: ['sites', 'code'] });
  // The machine files land side by side (by their names) in core/scripts/plugins/matomo/.
  assert.deepStrictEqual(manifest.scripts.machine.map((f: string) => path.basename(f)), ['matomo-site.php', ...PAGES, 'site.feature']);
  assert.deepStrictEqual(manifest.features, ['features/matomo.feature', 'features/matomo-runtimes.feature']);
  assert.strictEqual(manifest.featuresSite, 'cmd-matomo-project.sh ci-matomo --install --add-users --sample-data --runtime docker', 'CI builds a site on Docker Compose for the features');
  assert.strictEqual(pkg.dependencies, undefined, 'the plugin needs no other package at run time');
  assert.strictEqual(manifest.settingsFile, undefined, 'it has nothing to configure');
  assert.ok(manifest.summary.length <= 110, 'the catalogue line shows at most 110 characters');
});

test('every command finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/matomo\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(FUN, new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-matomo-project.sh'), /^# workspace-name: Matomo \(web analytics\)$/m, 'the builder carries the name the Build list shows');
  assert.doesNotMatch(read('commands/cmd-tools-matomo-cli.sh'), /^# workspace-name:/m, 'a tool is not a builder');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

const PHP = spawnSync('php', ['--version'], { encoding: 'utf8' }).status === 0;

test('the site script parses', { skip: PHP ? false : 'no php on this machine (the workspace runs PHP in containers only); the CI runner has one' }, () => {
  const r = spawnSync('php', ['-l', path.join(PKG, 'scripts/matomo-site.php')], { encoding: 'utf8' });
  assert.strictEqual(r.status, 0, r.stdout + r.stderr);
});

test('the release is pinned: the zip of the release, its digest checked, and nothing put in place when it differs', () => {
  assert.match(FUN, /^readonly MATOMO_RELEASE='6\.0\.0';$/m);
  assert.match(FUN, /^readonly MATOMO_SHA256='[0-9a-f]{64}';$/m);
  assert.match(FUN, /^readonly MATOMO_DOWNLOAD="https:\/\/github\.com\/matomo-org\/matomo\/releases\/download\/\$\{MATOMO_RELEASE\}\/matomo-\$\{MATOMO_RELEASE\}\.zip";$/m);
  const fetch = fn('matomo_fetch');
  assert.match(fetch, /for i in 1 2 3 4 5 ; do/, 'the download is tried again');
  assert.match(fetch, /sha256sum -c/, 'the digest is checked');
  assert.ok(fetch.indexOf('sha256sum -c') < fetch.indexOf('unzip'), 'before anything is unpacked');
  assert.match(fetch, /nothing is put in place/);
});

test('a zip that is not the pinned one is refused, and nothing is put in place', () => {
  const d = folder();
  fs.mkdirSync(path.join(d, 'matomo'));
  // curl answers with a file that is not the release.
  const r = bash(`curl() { local o="" ; while [ $# -gt 0 ] ; do [ "$1" = -o ] && o="$2" ; shift ; done ; echo not-the-release > "$o" ; }\nmatomo_fetch "${d}"`, d);
  assert.notStrictEqual(r.status, 0);
  assert.match(r.out, /is not the one this plugin pins/);
  assert.ok(!fs.existsSync(path.join(d, 'web')), 'web/ was not made');
  assert.ok(!fs.existsSync(path.join(d, 'matomo', 'release.zip')), 'the wrong zip was removed');
});

test('the installer is Matomo\'s own, the workspace account its superuser, and the site then works offline', () => {
  const install = fn('matomo_install');
  assert.match(install, /matomo_input \| matomo_site install/);
  assert.match(install, /config:set --section=General --key=enable_internet_features --value=0/);
  assert.match(fn('matomo_input'), /MATOMO_LOGIN="\$\{account_name\}" MATOMO_PASSWORD="\$\{account_pass\}"/, 'the workspace account, its password on the input');
  assert.match(fn('matomo_site'), /ddev exec "php \/var\/www\/html\/\$\{MATOMO_FILES\}\/matomo-site\.php \$1 /, 'the script runs in the web container');
});

test('the build refuses what it should, and the runtimes it is not proven on, before anything is changed', () => {
  const build = fn('matomo_build');
  const changes = build.indexOf('drop_database');
  for (const refusal of [
    /Matomo builds on DDEV, Docker Compose and Podman for now/,
    /This plugin builds Matomo \$\{MATOMO_RELEASE\}, the release it pins/,
    /--add-users needs --install/,
    /--sample-data needs --install/,
    /the workspace account is named \$\{account_name\}|The workspace account is named \$\{account_name\}/,
    /must be small letters, digits and dashes/,
    /Matomo needs about \$\{MATOMO_MEMORY_MB\} MB of free memory/,
  ]) {
    const at = build.search(refusal);
    assert.ok(at > 0, `the build says ${refusal}`);
    assert.ok(at < changes, `it says ${refusal} before anything is changed`);
  }
  assert.match(build, /case "\$\{runtime\}" in\n\s+ddev\|docker\|podman\) ;;/, 'DDEV, Docker Compose and Podman only');
});

test('the functions carry the names the core\'s tools look for, and the default accounts with their access', () => {
  for (const name of ['set_matomo_users', 'add_matomo_users', 'cancel_matomo_users', 'testing_configure_matomo', 'matomo_build', 'matomo_cli_tool']) {
    assert.match(FUN, new RegExp(`^function ${name}\\(\\) \\{`, 'm'), `${name} is defined`);
  }
  const r = bash('set_matomo_users ; for u in "${users[@]}" ; do n="user_${u}_name" ; a="user_${u}_access" ; m="user_${u}_mail" ; echo "${!n} ${!a} ${!m}" ; done', folder());
  assert.strictEqual(r.status, 0, r.out);
  assert.deepStrictEqual(r.out.trim().split('\n'), ['administrator superuser administrator@example.com', 'editor write editor@example.com', 'viewer view viewer@example.com']);
  assert.match(fn('cancel_matomo_users'), /matomo_site cancel/);
});

test('the site script works through the analytics\' own front doors, its secrets on its input, its token short-lived', () => {
  assert.doesNotMatch(SITE, /require(_once)?\s*\(?['"][^'"]*(core|plugins)\//, 'it loads no code of the analytics: it talks to it over HTTP');
  assert.match(SITE, /stream_get_contents\(STDIN\)/, 'what it reads comes on its input');
  assert.match(SITE, /'expireHours' => 1/, 'its API token expires within the hour');
  assert.match(SITE, /module=Installation&action=/, 'the installer is the web installer');
  assert.match(SITE, /subscribe_newsletter|newsletter boxes stay unticked/, 'it says the newsletters stay off');
  assert.doesNotMatch(SITE, /setup_geoip2' => '1'/, 'GeoIP is not set up');
  assert.match(SITE, /\/matomo\.php/, 'the visits go through the Tracking API');
  assert.match(SITE, /PrivacyManager\.deleteDataSubjects/, 'the tidy removes a run\'s visits with the GDPR tools');
});

test('the testing setup adds the pack, the users registry and the site to cucumber.js once, and keeps what is there', () => {
  const d = folder();
  fs.writeFileSync(path.join(d, 'package.json'), JSON.stringify({ name: 'site', devDependencies: { 'webship-js': '^2.0.20' } }));
  fs.writeFileSync(path.join(d, 'cucumber.js'), [
    'module.exports = {',
    '  default: {',
    '    require: [',
    "      'node_modules/webship-js/tests/step-definitions/**/*.js',",
    '    ],',
    '    worldParameters: {',
    "      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',",
    '    },',
    '  },',
    '};',
    '',
  ].join('\n'));
  fs.mkdirSync(path.join(d, 'matomo'));
  fs.writeFileSync(path.join(d, 'matomo', 'env'), 'MATOMO_URL=https://analytics.ddev.site\n');
  const stubs = 'matomo_is_project() { return 0 ; }\nmatomo_wait() { return 0 ; }\nadd_matomo_users() { return 0 ; }\n';
  const first = bash(`${stubs}WORKSPACE_SCRIPTS=/nowhere testing_configure_matomo "${d}"`, d);
  assert.strictEqual(first.status, 0, first.out);
  const pkgJson = JSON.parse(fs.readFileSync(path.join(d, 'package.json'), 'utf8'));
  assert.strictEqual(pkgJson.devDependencies['@webship-js/matomo-steps'], '^2.0.0');
  const once = fs.readFileSync(path.join(d, 'cucumber.js'), 'utf8');
  assert.match(once, /'node_modules\/@webship-js\/matomo-steps\/tests\/step-definitions\/\*\*\/\*\.js',/);
  assert.match(once, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail',/);
  assert.match(once, /site: process\.env\.ANALYTICS_SITE \|\| 'Webship test site',/);
  assert.match(once, /testPages: process\.env\.ANALYTICS_TEST_PAGES \|\| '\/webship-test\/',/);
  assert.match(once, /manager: process\.env\.MANAGER \|\| 'administrator',/);
  for (const handle of ['administrator', 'editor', 'viewer']) {
    assert.match(once, new RegExp(`${handle}: \\{ username: process\\.env\\.ANALYTICS_${handle.toUpperCase()}_USER \\|\\| '${handle}', password: process\\.env\\.ANALYTICS_${handle.toUpperCase()}_PASSWORD \\|\\| '[^']+' \\},`));
  }
  assert.match(once, /process\.env\.LAUNCH_URL \|\| 'https:\/\/analytics\.ddev\.site'/, 'the address of the site');
  const second = bash(`${stubs}WORKSPACE_SCRIPTS=/nowhere testing_configure_matomo "${d}"`, d);
  assert.strictEqual(second.status, 0, second.out);
  assert.strictEqual(fs.readFileSync(path.join(d, 'cucumber.js'), 'utf8'), once, 'a second run changes nothing');
});

test('the CLI tool\'s --run takes a command of the console and its options, nothing else', () => {
  const tool = fn('matomo_cli_tool');
  assert.match(tool, /matomo_exec "\.\/console \$\{RUN\}"/);
  const guard = /\^\[a-z\]\[a-z0-9:-\]\*\(\[\[:space:\]\]\+--\?\[A-Za-z0-9=\._\/:@-\]\+\)\*\$/;
  assert.match(tool, guard, 'a pattern guards it');
  const ok = (cmd: string) => bash(`[[ "${cmd}" =~ ^[a-z][a-z0-9:-]*([[:space:]]+--?[A-Za-z0-9=._/:@-]+)*$ ]] && echo yes || echo no`, folder()).out.trim();
  assert.strictEqual(ok('core:version'), 'yes');
  assert.strictEqual(ok('core:archive --force-all-websites'), 'yes');
  assert.strictEqual(ok('core:version; rm -rf /'), 'no');
  assert.strictEqual(ok('core:version && id'), 'no');
});

test('the assistant is told how to build, test and tidy a site, and which agent does what', () => {
  const text = assistantContext();
  for (const s of ['cmd-matomo-project.sh <name> --install --add-users --sample-data', 'cmd-tools-matomo-cli.sh <name>', '--tidy', '--archive',
    'administrator (superuser)', 'container', 'matomo-site-builder', 'matomo-tester', 'matomo-scenarios', '/matomo-test <site>', 'matomo-build-and-test']) {
    assert.ok(text.includes(s), `it says ${s}`);
  }
});

test('the docs say container-based, name only what ships, and carry no personal value', () => {
  const readme = read('README.md');
  assert.match(readme.replace(/\s+/g, ' '), /container-based \(DDEV by default\)/);
  for (const name of [...COMMANDS, ...AGENTS, ...SKILLS, ...AI_COMMANDS, ...PROMPTS]) assert.ok(readme.includes(name), `the README names ${name}`);
  for (const f of ['README.md', 'scripts/functions/fun-matomo.sh', 'scripts/matomo-site.php', 'src/index.ts']) {
    const src = read(f);
    assert.doesNotMatch(src, /\/home\/[a-z]/, `${f} names no home folder`);
    for (const m of src.match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}/g) || []) assert.match(m, /@example\.(com|org)$/, `${f}: ${m} is not an example address`);
  }
});
