#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its project in containers and its host name.')
parser.add_argument('--runtime',
                    dest='RUNTIME',
                    default="_none_",
                    choices=['ddev', 'docker', 'podman'],
                    help='The container runtime to build on: ddev (the default), docker (Docker Compose) or podman. Matomo is not proven on Lando, Docksal or Kubernetes yet.')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Run Matomo\'s own web installer with the workspace account as its superuser and the website "Webship test site", then set the site to work offline. Without it the site is left at Matomo\'s installer.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='With --install, add the default accounts the test scenarios sign in as: administrator (superuser), editor (write access to the test website) and viewer (view access).')
parser.add_argument('-s', '--sample-data',
                    action='store_true',
                    default=False,
                    help='With --install, add the sample data the step pack reads: test pages that carry the tracking code, five visits on each of the seven days before today, the goal "Contact page" and the segment "Visits from a campaign", archived.')
parser.add_argument('-v', '--release',
                    dest='MATOMO_VERSION',
                    default="",
                    help='The release of Matomo: only 6.0.0, the release this plugin pins (its zip\'s digest checked), is built. Example: --release 6.0.0')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the site in a browser when it is ready.')
ARGEOF
