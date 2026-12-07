#!/usr/bin/env bash

# Matomo for the Webship Workspace: build a site of Matomo (the open-source web analytics) on the Workspace's php stack
# from the release zip this plugin pins (checked against the release's digest), install it with Matomo's own web
# installer (its forms, sent from inside the web container), set it to work offline, make its default accounts, its
# sample data (test pages that carry the tracking code, seven days of visits, a goal, a segment) and wire its step pack
# into the testing setup.
#
# Placed by `plugins.sh --install matomo` in core/scripts/plugins/matomo/functions/, where bootstrap sources it after
# the core's own functions. Everything runs in containers, never on the host:
#   - DDEV (the default): a php project (Apache, PHP 8.4, MariaDB 11.4) with Matomo in web/, at https://<name>.ddev.site.
#   - Docker Compose and Podman (--runtime docker|podman), through the core's runtime layer: the same php stack, at the
#     address the runtime gives it (http://127.0.0.1:<port>).
# Lando, Docksal and Kubernetes are not proven yet: asked for one, the builder says so and changes nothing.
# The site's accounts and data go through Matomo's own front doors in the web container (matomo-site.php): its web
# installer, its HTTP API and its Tracking API. What they read (accounts, passwords) comes on their input, never on a
# command line.
#
# The container tool has no project type for Matomo, so a site of this plugin is recognised by a file on DDEV
# (.ddev/config.matomo.yaml, written by the builder), and by the plugin's claim elsewhere.
# Four names are the ones the core's tools look for:
#   set_matomo_users          the default accounts                     (cmd-tools-add-users.sh <project> matomo)
#   add_matomo_users          make them, with their access              (the same tool, and --add-users of the builder)
#   cancel_matomo_users       keep them from signing in (deleted)       (cmd-tools-cancel-users.sh <project> matomo)
#   testing_configure_matomo  the step pack in the testing stack        (cmd-tools-testing.sh <project>)

# The step pack a site is tested with, and the release line it is required at.
readonly MATOMO_STEPS_PACKAGE='@webship-js/matomo-steps';
readonly MATOMO_STEPS_VERSION='^2.0.0';

# The release this plugin pins, and the digest of its zip (the one GitHub gives for the release's asset).
readonly MATOMO_RELEASE='6.0.0';
readonly MATOMO_SHA256='f3ce55a493a2526acfa53211d99ac5539eeec0ec52188f7940ebc5377dadf19a';
readonly MATOMO_DOWNLOAD="https://github.com/matomo-org/matomo/releases/download/${MATOMO_RELEASE}/matomo-${MATOMO_RELEASE}.zip";

# The folder of a site with the plugin's script, and the folder Matomo is in (the site's document root).
readonly MATOMO_FILES='matomo';
readonly MATOMO_DOCROOT='web';

# The free memory a build asks for, in MB: Apache and PHP (the archiving), beside MariaDB.
readonly MATOMO_MEMORY_MB=1024;

# The project's PHP and database: Matomo 6 asks for PHP 8.1 or later and MySQL 5.5 / MariaDB or later.
readonly MATOMO_PHP='8.4';
readonly MATOMO_DATABASE='mariadb:11.4';

# The default accounts, the ones a scenario signs in as: administrator (superuser), editor (write access to the test
# website), viewer (view access). Accounts are configuration, made once on the site; a test suite never creates or
# deletes one. The workspace account, Matomo's superuser made by its installer with --install, is not in this list.
function set_matomo_users() {
  users=(administrator editor viewer);
  local user ;
  for user in "${users[@]}" ; do
    printf -v "user_${user}_name" '%s' "${user}" ;
    printf -v "user_${user}_mail" '%s' "${user}@example.com" ;
    printf -v "user_${user}_password" '%s' 'dD.123123ddd' ;
  done
  user_administrator_access='superuser' ;
  user_editor_access='write' ;
  user_viewer_access='view' ;
}

# The runtime of the project in this folder, or of a new build (--runtime, else the workspace's setting, else DDEV).
# A core without the runtime layer has DDEV only.
function matomo_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of "$@" ; else echo 'ddev' ; fi
}

# The address of the site in this folder (or of a new build named PROJECT_NAME, on DDEV); on another runtime the one
# the runtime gives it.
function matomo_url() {
  if [ "$(matomo_runtime)" != 'ddev' ] && declare -f rt_url > /dev/null ; then rt_url ; return ; fi
  echo "https://${1:-${PROJECT_NAME}}.ddev.site" ;
}

# Is this folder a Matomo site of this plugin? On DDEV the builder leaves .ddev/config.matomo.yaml in it; on another
# runtime the project carries the plugin's claim.
function matomo_is_project() {
  local project_path="$1" ;
  [ -f "${project_path}/.ddev/config.matomo.yaml" ] && return 0 ;
  if declare -f rt_is_platform > /dev/null ; then rt_is_platform "${project_path}" matomo ; return $? ; fi
  return 1 ;
}

# Go to the project a tool was asked about, or say why not.
function matomo_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! matomo_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a Matomo site of this plugin." ;
    return 1 ;
  fi
  matomo_refresh_files "${project_path}" || return 1 ;
  cd "${project_path}" || return 1 ;
}

# The site's copy of the plugin's script (matomo/), brought up to the installed plugin's, so a plugin updated with
# --install reaches the sites built before it. The site's own values (matomo/env) stay.
function matomo_refresh_files() {
  local project_path="$1" from="${WORKSPACE_SCRIPTS}/plugins/matomo" ;
  [ -d "${project_path}/${MATOMO_FILES}" ] || return 0 ;
  if [ -f "${from}/matomo-site.php" ] && ! cmp -s "${from}/matomo-site.php" "${project_path}/${MATOMO_FILES}/matomo-site.php" ; then
    cp "${from}/matomo-site.php" "${project_path}/${MATOMO_FILES}/matomo-site.php" || return 1 ;
  fi
}

# A value of the site's own values (matomo/env), never printed by the tools: MATOMO_RELEASE, MATOMO_URL.
function matomo_setting() {
  sed -n "s/^$1=\\(.*\\)\$/\\1/p" "${2:-.}/${MATOMO_FILES}/env" 2>/dev/null | head -n 1 ;
}

# The free memory of this machine, in MB (what the kernel says is available).
function matomo_free_memory() {
  awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2>/dev/null ;
}

# The release zip (with retries), checked against its digest, unpacked into web/: nothing else is put in place.
function matomo_fetch() {
  # Two declarations: the words of one are all expanded before any is assigned.
  local project_path="$1" i ;
  local zip="${project_path}/${MATOMO_FILES}/release.zip" ;
  echo "Fetching Matomo ${MATOMO_RELEASE} from ${MATOMO_DOWNLOAD}." ;
  for i in 1 2 3 4 5 ; do
    curl -fsSL --retry 3 --connect-timeout 30 -o "${zip}" "${MATOMO_DOWNLOAD}" < /dev/null && break ;
    [ "${i}" = 5 ] && { echo "Matomo could not be fetched from ${MATOMO_DOWNLOAD}." ; return 1 ; } ;
    sleep 5 ;
  done
  if ! echo "${MATOMO_SHA256}  ${zip}" | sha256sum -c --quiet - > /dev/null 2>&1 ; then
    rm -f "${zip}" ;
    echo "The zip of Matomo ${MATOMO_RELEASE} is not the one this plugin pins (sha256 ${MATOMO_SHA256:0:12}…): nothing is put in place." ;
    return 1 ;
  fi
  local unpack ; unpack="$(mktemp -d -p "${project_path}")" || return 1 ;
  ( cd "${unpack}" && unzip -q "${zip}" ) || { rm -rf "${unpack}" ; echo "The zip of Matomo could not be unpacked (is unzip there?)." ; return 1 ; } ;
  rm -rf "${project_path:?}/${MATOMO_DOCROOT}" && mv "${unpack}/matomo" "${project_path}/${MATOMO_DOCROOT}" || return 1 ;
  rm -rf "${unpack}" "${zip}" ;
}

# Write the project's files: the plugin's script and the test pages, and on DDEV the claim (.ddev/config.matomo.yaml);
# on another runtime the plugin's claim.
function matomo_write_config() {
  local project_path="$1" runtime="${2:-ddev}" ;
  local from="${WORKSPACE_SCRIPTS}/plugins/matomo" ;
  if [ ! -f "${from}/matomo-site.php" ] || [ ! -f "${from}/privacy.html" ] ; then
    echo "matomo-site.php or the test pages are not in ${from}: install the plugin (plugins.sh --install matomo)." ;
    return 1 ;
  fi
  mkdir -p "${project_path}/${MATOMO_FILES}" || return 1 ;
  cp "${from}/matomo-site.php" "${project_path}/${MATOMO_FILES}/" || return 1 ;
  if [ "${runtime}" != 'ddev' ] ; then
    ( cd "${project_path}" && rt_claim matomo ) || return 1 ;
    return 0 ;
  fi
  cat > "${project_path}/.ddev/config.matomo.yaml" <<YAMLEOF
# Matomo in this project: the release ${MATOMO_RELEASE} in ../${MATOMO_DOCROOT}, the site's own values in
# ../${MATOMO_FILES}/env. Written by the Matomo builder of the workspace; build again rather than editing.
web_environment:
  - MATOMO_RELEASE=${MATOMO_RELEASE}
YAMLEOF
}

# The test pages that carry the tracking code, put at web/webship-test/ for the sample data and the step pack (the
# plugin's install places them beside its script).
readonly MATOMO_TEST_PAGES='index.html products.html contact.html search.html privacy.html';
function matomo_test_pages() {
  local page ;
  mkdir -p "${MATOMO_DOCROOT}/webship-test" || return 1 ;
  for page in ${MATOMO_TEST_PAGES} ; do
    cp "${WORKSPACE_SCRIPTS}/plugins/matomo/${page}" "${MATOMO_DOCROOT}/webship-test/${page}" || return 1 ;
  done
}

# The site's own values (matomo/env, which only you can read): its release and its address. Matomo keeps its
# database's values and its salt in its own config/config.ini.php.
function matomo_write_env() {
  local project_path="$1" base_url="$2" ;
  ( umask 077 && cat > "${project_path}/${MATOMO_FILES}/env" <<ENVEOF
# The values of this Matomo site, made by the Matomo builder of the workspace; never printed.
MATOMO_RELEASE=${MATOMO_RELEASE}
MATOMO_URL=${base_url}
ENVEOF
  ) ;
}

# Run a command line in the web container, in Matomo's folder; what is piped in reaches it.
function matomo_exec() {
  ddev exec "cd /var/www/html/${MATOMO_DOCROOT} && $1" ;
}

# The answer of Matomo's front page, asked in the web container: 200 once the site is up (its installer before it is
# installed, its sign-in page after).
function matomo_probe() {
  ddev exec "curl -s -o /dev/null -m 15 -w '%{http_code}' http://127.0.0.1/index.php" < /dev/null 2>/dev/null | tr -d '\r' | tail -1 ;
}

# Wait until the site answers, in the project's folder: up to five minutes.
function matomo_wait() {
  local attempt code="" ;
  for attempt in $(seq 1 100) ; do
    code="$(matomo_probe)" ;
    [ "${code}" = '200' ] && return 0 ;
    sleep 3 ;
  done
  echo "Matomo did not answer (its front page: ${code:-none}); the end of the web server's log:" ;
  ddev logs --tail 40 < /dev/null 2>/dev/null ;
  return 1 ;
}

# Run a command of matomo-site.php in the web container, for the site's address. Its input (the acting superuser's
# login and password, accounts) travels on its standard input, never on a command line.
function matomo_site() {
  local base_url ; base_url="$(matomo_setting MATOMO_URL)" ;
  ddev exec "php /var/www/html/${MATOMO_FILES}/matomo-site.php $1 ${base_url:-$(matomo_url)}" ;
}

# The input of matomo-site.php, as the workspace account (the superuser its installer made): JSON on stdout, the
# password from the workspace's settings. Extra keys come as name=value arguments (JSON values).
function matomo_input() {
  MATOMO_LOGIN="${account_name}" MATOMO_PASSWORD="${account_pass}" MATOMO_MAIL="${account_mail:-${account_name}@example.com}" python3 -c '
import json, os, sys
d = {"login": os.environ["MATOMO_LOGIN"], "password": os.environ["MATOMO_PASSWORD"], "email": os.environ["MATOMO_MAIL"]}
for a in sys.argv[1:]:
    k, _, v = a.partition("=")
    d[k] = json.loads(v)
print(json.dumps(d))' "$@" ;
}

# Matomo's own archiving (console core:archive), once: the reports of the visits so far.
function matomo_archive() {
  local base_url ; base_url="$(matomo_setting MATOMO_URL)" ;
  matomo_exec "./console core:archive --url=${base_url:-$(matomo_url)}/" < /dev/null > /dev/null 2>&1 || echo "Matomo's archiving did not run: the reports show the visits once it has (cmd-tools-matomo-cli.sh <site> --archive)." ;
}

# The release the site runs, as Matomo says it (console core:version).
function matomo_version() {
  matomo_exec "./console core:version" < /dev/null 2>/dev/null | tr -d '\r' | tail -n 1 ;
}

# Matomo's own web installer, its forms sent from inside the web container (matomo-site.php install): the workspace
# account as its superuser, the first website "Webship test site" at the site's address. Then the site works offline
# (enable_internet_features = 0: no marketplace, update check or feed).
function matomo_install() {
  matomo_input | matomo_site install || { echo "Matomo's installer did not complete." ; return 1 ; } ;
  matomo_exec "./console config:set --section=General --key=enable_internet_features --value=0" < /dev/null > /dev/null \
    || { echo "Matomo's settings could not be written (enable_internet_features)." ; return 1 ; } ;
}

# The default accounts (set_matomo_users) as the accounts of matomo-site.php: rows travel in MATOMO_ROWS.
function matomo_json_accounts() {
  local user user_name user_mail user_password user_access rows="" ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_mail="user_${user}_mail"; user_password="user_${user}_password"; user_access="user_${user}_access";
    rows="${rows}${!user_name}"$'\x1f'"${!user_mail}"$'\x1f'"${!user_password}"$'\x1f'"${!user_access:-view}"$'\x1e' ;
  done
  MATOMO_ROWS="${rows}" python3 -c '
import json, os
rows = [r.split("\x1f") for r in os.environ["MATOMO_ROWS"].split("\x1e") if r]
print(json.dumps([{"login": l, "email": m, "password": p, "access": a} for l, m, p, a in rows]))' ;
}

# The sample data: the goal "Contact page", the segment "Visits from a campaign", the same five visits on each of the
# seven days before today (through the Tracking API), then the archiving.
function matomo_sample() {
  matomo_input | matomo_site goals && matomo_input | matomo_site segments && matomo_input days=7 | matomo_site visits || return 1 ;
  matomo_archive ;
}

# Build a Matomo site from nothing: the project and the release zip (its digest checked); with --install Matomo's own
# installer, the workspace account its superuser; with --add-users the default accounts; with --sample-data the test
# pages' visits, a goal and a segment. Without --install the site is left at Matomo's own installer, for a person to
# fill in.
function matomo_build() {
  trim_project_name ;
  local release="${MATOMO_VERSION:-${site_matomo_release:-${MATOMO_RELEASE}}}" ;
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  local runtime ; runtime="$(cd "${WORKSPACE_ROOT}/${doc_name}" && matomo_runtime)" ;

  case "${runtime}" in
    ddev|docker|podman) ;;
    *) echo "Matomo builds on DDEV, Docker Compose and Podman for now (--runtime ddev, docker or podman), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if [ "${runtime}" != 'ddev' ] && ! declare -f rt_claim > /dev/null ; then
    echo "--runtime ${runtime} needs a Webship Workspace whose runtimes know a platform's projects (rt_claim): update the workspace, or build on DDEV. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${release}" != "${MATOMO_RELEASE}" ] ; then
    echo "This plugin builds Matomo ${MATOMO_RELEASE}, the release it pins (its zip's digest checked), not ${release}. Nothing was changed." ;
    exit 1 ;
  fi
  if [ "${ADD_USERS}" == 'yes' ] && [ "${INSTALL}" != 'yes' ] ; then
    echo "--add-users needs --install: the default accounts go into the site --install sets up." ;
    exit 1 ;
  fi
  if [ "${SAMPLE_DATA}" == 'yes' ] && [ "${INSTALL}" != 'yes' ] ; then
    echo "--sample-data needs --install: the visits go to the website --install sets up." ;
    exit 1 ;
  fi
  if [ "${INSTALL}" == 'yes' ] && [[ "${account_name}" =~ ^(administrator|editor|viewer|anonymous)$ ]] ; then
    echo "The workspace account is named ${account_name}, as one of the default accounts (administrator, editor, viewer) or Matomo's anonymous user: give the workspace account another name. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local free ; free="$(matomo_free_memory)" ;
  if [ -n "${free}" ] && [ "${free}" -lt "${MATOMO_MEMORY_MB}" ] ; then
    echo "Matomo needs about ${MATOMO_MEMORY_MB} MB of free memory (Apache and PHP, and MariaDB); this machine has ${free} MB available now. Stop a site you do not need, then build again. Nothing was changed." ;
    exit 1 ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  # A project of the same name goes first, with its containers and its volumes (Matomo's database).
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}/${MATOMO_FILES}" ;
  cd "${project_path}" || exit 1 ;

  matomo_fetch "${project_path}" || exit 1 ;
  if [ "${runtime}" = 'ddev' ] ; then
    ddev config --project-type=php --docroot=${MATOMO_DOCROOT} --php-version=${MATOMO_PHP} --webserver-type=apache-fpm \
      --project-name=${PROJECT_NAME} --database=${MATOMO_DATABASE} --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  else
    # The runtime's own project: Docker Compose or Podman, through the runtime layer: its php stack.
    ddev config --project-type=php --docroot=${MATOMO_DOCROOT} --php-version=${MATOMO_PHP} --project-name=${PROJECT_NAME} \
      --database=${MATOMO_DATABASE} --auto < /dev/null || exit 1 ;
  fi
  matomo_write_config "${project_path}" "${runtime}" || exit 1 ;
  matomo_test_pages || exit 1 ;
  # The address once the runtime has given the project its port.
  local base_url ; base_url="$(matomo_url)" ;
  matomo_write_env "${project_path}" "${base_url}" || exit 1 ;

  echo "Starting the project: PHP ${MATOMO_PHP} and $(echo "${MATOMO_DATABASE}" | sed 's/^mariadb:/MariaDB /')." ;
  ddev_up start -y < /dev/null || exit 1 ;
  matomo_wait || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Running Matomo's own installer: the workspace account (${account_name}) as its superuser." ;
    matomo_install || exit 1 ;
    if [ "${ADD_USERS}" == 'yes' ] ; then
      set_matomo_users ;
      add_matomo_users || exit 1 ;
      cd "${project_path}" || exit 1 ;
      users=() ;
    fi
    if [ "${SAMPLE_DATA}" == 'yes' ] ; then
      echo "Adding the sample data: the goal \"Contact page\", the segment \"Visits from a campaign\", five visits on each of the seven days before today, archived." ;
      matomo_sample || exit 1 ;
    fi
    echo "${doc_name} ${PROJECT_NAME} has been installed: Matomo $(matomo_version)." ;
    echo "The site: ${base_url} (the test pages at ${base_url%/}/webship-test/)" ;
    echo "The workspace account signs in as ${account_name}, Matomo's superuser." ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready at ${base_url}: Matomo's own installer, for a person to fill in." ;
    echo "Build it again with --install (and --add-users, --sample-data) for the workspace account as its superuser and the default accounts." ;
  fi

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# Make the default accounts, or give them back their passwords and access. The list is loaded by the caller
# (set_matomo_users): the core's add_users, the builder, the tool.
function add_matomo_users() {
  matomo_enter_project || return 1 ;
  local user user_name user_mail user_password user_access ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_mail="user_${user}_mail"; user_password="user_${user}_password"; user_access="user_${user}_access";
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!user_name}";
    echo "      User mail: ${!user_mail}";
    echo "  User password: ${!user_password}";
    echo "    User access: ${!user_access:-view}";
    echo " ================================================================= ";
  done
  matomo_input "accounts=$(matomo_json_accounts)" | matomo_site accounts > /dev/null ;
  local status=$? ;
  cd ${WORKSPACE_ROOT}/${doc_name};
  return ${status} ;
}

# Keep the default accounts from signing in: Matomo has no way to suspend an account, so they are deleted (their
# access with them); --add-users makes them again. Never the workspace account.
function cancel_matomo_users() {
  matomo_enter_project || return 1 ;
  local user user_name user_mail names=() ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_mail="user_${user}_mail";
    echo " ---------------------------------------------------------------- ";
    echo "      User name: ${!user_name}";
    echo "      User mail: ${!user_mail}";
    echo " ================================================================= ";
    names+=("${!user_name}") ;
  done
  matomo_input "logins=$(python3 -c 'import json, sys; print(json.dumps(sys.argv[1:]))' "${names[@]}")" | matomo_site cancel ;
  local status=$? ;
  cd ${WORKSPACE_ROOT}/${doc_name};
  return ${status} ;
}

# What cmd-tools-matomo-cli.sh does: the first of --add-users, --cancel-users, --sample-data, --archive, --tidy, --run
# that was asked for; with none of them, what the site is and its counts.
function matomo_cli_tool() {
  trim_project_name ;
  matomo_enter_project || exit 1 ;

  [ "$(matomo_probe)" = '200' ] || ddev start -y < /dev/null > /dev/null || exit 1 ;
  matomo_wait > /dev/null || { echo "Matomo of ${PROJECT_NAME} does not answer; start it again (ddev restart in ${doc_name}/${PROJECT_NAME})." ; exit 1 ; } ;

  set_matomo_users ;
  if [ "${ADD_USERS}" == 'yes' ] ; then
    add_matomo_users ;
  elif [ "${CANCEL_USERS}" == 'yes' ] ; then
    cancel_matomo_users ;
  elif [ "${SAMPLE_DATA}" == 'yes' ] ; then
    matomo_sample ;
  elif [ "${ARCHIVE}" == 'yes' ] ; then
    matomo_archive && echo "The reports are archived." ;
  elif [ "${TIDY}" == 'yes' ] ; then
    # What a test run left: the privacy settings put back, the goals, websites and segments that are not the sample
    # data's, the visits it made today, and an address blocked after refused sign-ins.
    matomo_input | matomo_site tidy ;
    # The addresses Matomo blocked after refused sign-ins (a test run refuses some on purpose).
    matomo_exec "./console login:unblock-blocked-ips" < /dev/null > /dev/null && echo "Blocked addresses unblocked." ;
  elif [ "${RUN}" != '_none_' ] ; then
    # A command of Matomo's own console, in the web container (core:version, core:archive …).
    if ! [[ "${RUN}" =~ ^[a-z][a-z0-9:-]*([[:space:]]+--?[A-Za-z0-9=._/:@-]+)*$ ]] ; then
      echo "--run takes a command of Matomo's console and its options, like \"core:version\" or \"core:archive --force-all-websites\"." ;
      exit 1 ;
    fi
    matomo_exec "./console ${RUN}" < /dev/null ;
  else
    echo "${doc_name}/${PROJECT_NAME}: Matomo $(matomo_version)" ;
    echo "  the site:  $(matomo_setting MATOMO_URL)" ;
    echo "  its counts: $(matomo_input | matomo_site counts 2>/dev/null | tr -d '\r' | tail -n 1)" ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of a Matomo site. The core's testing_configure calls this in the project folder
# once webship-js is scaffolded and before the dependencies are installed; for a project that is not one of this
# plugin's it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own, gives cucumber.js
# the tags that keep the pack's assertions that must fail out of a normal run, the website the reports are about, the
# address of the test pages, the account that removes what a scenario made (manager: administrator), and the users
# registry of the default accounts (a handle a scenario reads, mapped to an account; never the workspace account), and
# writes a first feature when the project has none of its own. Every part is skipped when it is already there, so a
# second run adds what the first missed and never resets a suite.
function testing_configure_matomo() {
  local project_path="$1";
  matomo_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Matomo: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Matomo step pack (${MATOMO_STEPS_PACKAGE} ${MATOMO_STEPS_VERSION}).";
  set_matomo_users ;
  local registry="" user user_name user_password ;
  for user in "${users[@]}" ; do
    user_name="user_${user}_name"; user_password="user_${user}_password";
    registry="${registry}${user}|${!user_name}|${!user_password}"$'\n' ;
  done

  local address ;
  address="$(cd "${project_path}" && matomo_setting MATOMO_URL)" ;
  [ -n "${address}" ] || address="$(cd "${project_path}" && matomo_url "$(sed -n 's/^name:[[:space:]]*"\{0,1\}\([A-Za-z0-9._-]*\)"\{0,1\}[[:space:]]*$/\1/p' .ddev/config.yaml 2>/dev/null | head -n 1)")" ;

  python3 - "${project_path}" "${MATOMO_STEPS_PACKAGE}" "${MATOMO_STEPS_VERSION}" 'ANALYTICS' "${registry}" "${address}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, prefix, registry, address = sys.argv[1:7]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=4) + '\n')
    print('  package.json: %s %s' % (pack, version))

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
            pad + "// The pack's assertions that must fail are no part of a normal run.",
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail',",
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  cucumber.js: the tags that keep the assertions that must fail out of a normal run')

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the users registry to.")
pad = world.group(1) + '  '
additions = []
if not re.search(r"^[ \t]*site:", src, re.M):
    additions += [
        pad + "// The website the reports are about, and the address of the test pages that carry its tracking code.",
        pad + "site: process.env.ANALYTICS_SITE || 'Webship test site',",
        pad + "testPages: process.env.ANALYTICS_TEST_PAGES || '/webship-test/',",
    ]
if not re.search(r"^[ \t]*manager:", src, re.M):
    additions += [
        pad + "// The account that removes what a scenario made and puts back a setting it changed: a superuser.",
        pad + "manager: process.env.MANAGER || 'administrator',",
    ]
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    rows = [r.split('|') for r in registry.splitlines() if r.strip()]
    additions += [
        pad + "// The users registry: a handle a scenario reads, mapped to an account of the site (the default accounts:",
        pad + "// cmd-tools-matomo-cli.sh --add-users). Override one with %s_<HANDLE>_USER and %s_<HANDLE>_PASSWORD." % (prefix, prefix),
        pad + "users: {",
    ]
    for handle, login, password in rows:
        env = '%s_%s' % (prefix, handle.upper())
        additions.append(pad + "  %s: { username: process.env.%s_USER || '%s', password: process.env.%s_PASSWORD || '%s' }," % (handle, env, login, env, password))
    additions.append(pad + "},")
    print('  cucumber.js: the users registry (%s)' % ', '.join(r[0] for r in rows))
if additions:
    src = src[:world.end()] + '\n' + '\n'.join(additions) + src[world.end():]
    print('  cucumber.js: the website, the test pages and the managing account')

# The address the suite opens when LAUNCH_URL is not set: the placeholder of the scaffold becomes the site's.
placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the site (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF

  # A first feature, when the project has none for the site yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/matomo/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the reports of the test website" ;
  fi

  # The scenarios sign in as the default accounts and read the sample data: make sure the site has the accounts, once
  # it answers again (installing the testing stack may restart the project).
  if ! ( cd "${project_path}" && matomo_wait > /dev/null 2>&1 ) ; then
    echo "  Matomo does not answer: is the site running (ddev start in ${project_path})? The default accounts were not checked." ;
  elif ! ( cd "${project_path}" && add_matomo_users > /dev/null 2>&1 ) ; then
    echo "  The default accounts could not be written (bash cmd-tools-matomo-cli.sh <site> --add-users says why)." ;
  else
    echo "  the default accounts are on the site (${users[*]})" ;
  fi
}
