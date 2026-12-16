#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Phoenix app in this workspace.')
parser.add_argument('-r', '--run',
                    default="_none_",
                    help='A mix task of the app, with its arguments, run with the MIX_ENV it is served in. Example: --run "phx.routes"')
parser.add_argument('-b', '--build',
                    action='store_true',
                    default=False,
                    help='Compile the app for production (its assets built and digested), migrate its database and serve it.')
parser.add_argument('-d', '--dev',
                    action='store_true',
                    default=False,
                    help='Serve the development server (MIX_ENV=dev) instead of the production build; --build goes back.')
parser.add_argument('-s', '--restart',
                    action='store_true',
                    default=False,
                    help='Serve the app again, as it was served (production or development).')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Add the default accounts. An account that is already there gets its password back.')
parser.add_argument('-x', '--cancel-users',
                    action='store_true',
                    default=False,
                    help='Remove the default accounts.')
ARGEOF
