#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the Matomo project in this folder.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Make the default accounts (administrator, editor and viewer), or give them back their passwords and access.')
parser.add_argument('-c', '--cancel-users',
                    action='store_true',
                    default=False,
                    help='Keep the default accounts from signing in: Matomo cannot suspend an account, so they are deleted; --add-users makes them again.')
parser.add_argument('-s', '--sample-data',
                    action='store_true',
                    default=False,
                    help='Add the sample data the step pack reads: the goal "Contact page", the segment "Visits from a campaign", five visits on each of the seven days before today, archived.')
parser.add_argument('-A', '--archive',
                    action='store_true',
                    default=False,
                    help='Run Matomo\'s archiving (console core:archive): the reports of the visits so far.')
parser.add_argument('-t', '--tidy',
                    action='store_true',
                    default=False,
                    help='Put back what a test run left: the privacy settings, the goals, websites and segments that are not the sample data\'s, the visits it made today (removed with Matomo\'s own GDPR tools), and an address blocked after refused sign-ins.')
parser.add_argument('-r', '--run',
                    dest='RUN',
                    default="_none_",
                    help='Run a command of Matomo\'s console in the web container. Example: --run "core:version"')
ARGEOF
