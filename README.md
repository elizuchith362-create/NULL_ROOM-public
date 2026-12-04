# NULL_ROOM — Public 3D Development Snapshot

This repository is a clean public snapshot of the active NULL_ROOM 3D development branch. It is separate from the private development repository and does not contain its branch history.

- Source repository: the private `NULL_ROOM` repository
- Source branch: feature/title-screen-ui-activation-2026-12-03
- Source revision: ba83c9d092981282243c0f4ceabe3ea43d3991a5
- Snapshot date: 2026-12-04
- Project directory: `.github/workflows/`
- Engine used by CI: Godot 4.7.2

## Scope

This is an active 3D development snapshot, not the official 2D release and not a statement that every feature has passed device testing. Pull requests run focused Godot 3D smoke tests, Web export validation, and Playwright browser-flow checks. Updates merged to `main` trigger the browser-playable Web build and deployment workflow.

## Licensing and assets

No project-wide open-source license is granted by this repository. Unless a separate license or written permission says otherwise, the code and original project materials remain subject to their applicable copyright.

Third-party plugins, textures, audio, and models may carry separate licenses and attribution requirements. Their individual terms take precedence. Public availability of this snapshot does not grant permission to reuse or redistribute assets whose rights have not been independently verified.

## Project layout

The Godot project is currently located in `.github/workflows/`. This is the existing project layout retained from the source branch; the directory also contains the GitHub Actions workflow file at its root.
