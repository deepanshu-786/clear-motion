# Contributing

Thanks for helping improve Clear Motion. Please open an issue with your macOS version, Mac architecture, Clear Motion version, and the smallest reproducible example. Avoid sharing private videos, paths with your name, or logs containing personal information. A synthetic sample is preferred.

For code changes, explain the behavior and why the solution works. Run `./scripts/test-core.sh` and build locally using `./scripts/build.sh`. Include focused tests when changing playback policy, interpolation planning, or file cleanup. Changes to native lock-screen behavior should describe their device/OS verification and known limitations. Do not propose disabling operating-system protections.

Preserve upstream copyright and notices. New code must be publishable under the repository license and must not embed proprietary assets or credentials. See [NOTICE.md](NOTICE.md) for dependencies and binary-distribution limitations.
