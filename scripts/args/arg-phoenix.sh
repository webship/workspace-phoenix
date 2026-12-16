#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its DDEV project and its host name.')
parser.add_argument('-v', '--views',
                    default="live",
                    choices=['live', 'controller'],
                    help='The pages the official generators make: live (live pages over a socket) or controller (pages rendered on each request). Both have the login, the registration, the settings and a list of products. [default %(default)s]')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Compile the app for production, migrate its database and serve it at the address of the project.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='With --install, add the default accounts: the ones the test scenarios log in as.')
parser.add_argument('-d', '--development',
                    action='store_true',
                    default=False,
                    help='With --install, serve the development server (MIX_ENV=dev) instead of the production build.')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the app in a browser when it is ready.')
ARGEOF
