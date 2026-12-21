# Changelog

All notable changes on the `1.0.x` branch of `@webship.co/workspace-phoenix`, newest first.
The format follows [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/).

## [1.0.3] - 2026-12-21

### Changed

- The builder caps the web and the database containers of a Phoenix project at 1 GB each (the web container was
  capped at 1.5 GB, the database not at all), and the testing hook adds the step pack at `^2.0.2`, the release
  that follows the steps standard ([#7](https://github.com/webship/workspace-phoenix/issues/7)).

## [1.0.2] - 2026-12-19

### Changed

- Users and roles in the README, and the strings in French (#5).

## [1.0.1] - 2026-12-18

### Changed

- The README: a Links block under the title and one Install section (#3).

## [1.0.0] - 2026-12-16

### Added

- feat: [#1](https://github.com/webship/workspace-phoenix/issues/1) Add a builder, a mix tool, the step pack and AI items for Phoenix ([#2](https://github.com/webship/workspace-phoenix/pull/2))

[1.0.3]: https://github.com/webship/workspace-phoenix/releases/tag/v1.0.3
[1.0.2]: https://github.com/webship/workspace-phoenix/releases/tag/v1.0.2
[1.0.1]: https://github.com/webship/workspace-phoenix/releases/tag/v1.0.1
[1.0.0]: https://github.com/webship/workspace-phoenix/releases/tag/v1.0.0
