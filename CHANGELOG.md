# Change Log

All notable changes to this project will be documented in this file.

## [2.4.0]

- Meme page: icon toolbar with tooltips (back in the upper left, download, edit, delete and a "more" menu with add to albums, generate description and refresh vectors). Previous and next arrows, also bound to the ← and → keys, with Esc to go back. Arrows stay inside an album when opened from one. A section lists the meme's search vectors and their state.
- Selection on the memes page and on album pages: check a card (Shift+click selects a range), then act on all selected memes from a top bar (add to albums, delete, generate descriptions, refresh vectors). Esc or the clear button empties the selection.
- "Add to albums" window: search and pick several albums or create a new one.
- Album page: icon top bar to add memes (searchable grid window), share (pick an approved user, change or revoke access), delete the album, and remove selected memes.
- New Jobs page: live counts and progress for description generation and search vectors, with "Missing" buttons to backfill.
- Icons from Lucide (ISC license).
- Search moved onto the memes page: one search bar with text, a keyword/vector toggle and an "Advanced" panel (library scope, tags, paths, embeddings). Results update as you type. The separate "Search memes" page is gone; its old URL redirects to the memes page.
- The same search bar is on album pages and in the album "Add memes" window.
- Memes are shown in the masonry layout only.
- Navigation: Upload and Settings are icons. Jobs, Users and About are tabs in Settings. Sign out is in the account menu.
- "Generate All" moved off the memes page; use Settings → Jobs → Missing.

## [2.3.1]

- Multi-user mode now uses the same pages and routes as single-user mode, scoped to the signed-in user. It restores filters, meme details and editing, tags, description generation, bulk generation, multi-file upload, path settings and live status updates.
- Tags and bulk generation runs are now per user. A migration gives each user a copy of the shared tags used on their memes.
- Added a user details page. Admins can remove a user and either transfer the user's content to another user or delete it.
- Added an albums page and "Add to album" on meme details pages.
- Live status updates now use an authenticated, per-user ActionCable stream.

## [2.3.0]

- Added opt-in OIDC sign-in for Synology DSM and Keycloak. Administrators create accounts, assign email addresses and roles, and control access.
- Added private libraries and albums, with read-only or read-write album sharing between users.
- Added a bootstrap task to assign an existing library to the first administrator.
- Added Docker startup retries for database preparation.
- Added an offline search relevance evaluator.

## [2.0.0] - 2025-11-03

Testing infrastructure and quality improvements:

- **Playwright E2E Testing**: Complete migration from Capybara to Playwright
  - 16 E2E tests with 100% passing rate (vs 13/15 with Capybara)
  - Zero flakiness (vs 13% flakiness rate with Capybara)
  - Better debugging with traces and time-travel inspector
  - Page Object Model pattern for improved maintainability
  - Full CI/CD integration with browser caching
- **Rails 8 Upgrade**: Updated from Rails 7.2 to 8.0.4 with optimized configuration
- **Development Tools**: Added mise for consistent development environment (Ruby 3.4.2, Python 3.12, Node 20)
- **Testing Infrastructure**: New rake tasks for E2E test database management
- **Code Cleanup**: Removed Capybara and Selenium dependencies (614 lines of code removed)
- **Documentation**: Comprehensive testing documentation in `playwright/README.md` and `CLAUDE.md`

Technical improvements:
- Enhanced CI pipeline with Playwright browser caching (saves 1-2 minutes per run)
- Test database seeding for isolated E2E tests
- Detailed test coverage comparison documentation

## 2025-2-15

Quality of life updates to the Pro version including:

- you can now [customize hosts names and ports](https://github.com/neonwatty/meme-search/tree/main?tab=readme-ov-file#custom-hosts-and-ports) for easier usage with NAS, Portainer, Unraid, or if you just need to customize! 
- 4 new image to text new models added ranging in size from 200M to 2B parameters: florence-2-base (new default), florence-2-large, smolvlm-256, smolvlm-500
- new model selection panel added in the pro app Settings so you select or change your image-to-text model
- moondream2 to current revision
- new test database added to image-to-text service for more comprehensive testing
- new [local docker compose files added](https://github.com/neonwatty/meme-search/tree/main?tab=readme-ov-file#building-the-app-locally-with-docker) for easier local building and testing
- gh action test and build scripts refactored for easier (local) testing


## 2025-1-30

Quality of life updates to the Pro version of Meme Search, including:

- bugfixes in the image-to-text service that makes cancelling failed jobs more reliable
- new custom ports / hosts options to more easily run the pro app with tools like Unraid and Portainer, or if you need to run its services on different ports / hosts
- new local build compose file for building and testing locally `docker-compose-pro-local-build.yml`
- new `grid view` in both home and search pages for a broader view of your memes (see animation below)

<p align="center">
<img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-grid-view-medium.webp" height="225">
</p>

Administrative updates including:

- new github actions for building and pushing the pro app and image-to-text module images to the github container registry
- weights have been removed from the image-to-text image for a smaller image size

## 2024-11-08

New Pro Version 1.0 Release!

The Pro version of Meme Search introduces the following new features:

1.  **Auto-Generate Meme Descriptions**

    Target specific memes for auto-description generation (instead of applying to your entire directory).

2.  **Manual Meme Description Editing**

    Edit or add descriptions manually for better search results, no need to wait for auto-generation if you don't want to.

3.  **Tags**

    Create, edit, and assign tags to memes for better organization and search filtering.

4.  **Faster Vector Search**

    Powered by Postgres and pgvector, enjoy faster keyword and vector searches with streamlined database transactions.

5.  **Keyword Search**

    Pro adds traditional keyword search in addition to semantic/vector search.

6.  **Directory Paths**

    Organize your memes across multiple subdirectories—no need to store everything in one folder.

7.  **New Organizational Tools**

    Filter by tags, directory paths, and description embeddings, plus toggle between keyword and vector search for more control.

## 2024-07-24

Version 1.1.3 released with a range of great updates to docker version of app

- Ability to use Nvidia GPU inside Docker Container added to compose file + other helpful cleanup from @thijsvanloef
- new action for docker build / docker-compose now pulls image from ghcr repo by default thanks to @jasonyang-ee
- docker build size roughly cut in half thanks to staged build commit by @StroescuTheo

## 2024-07-17

### Added

- Core tests added for query, imgs modules, add images re-indexing, remove image re-indexing

- A new "refresh index" button has been introduced to update the index when images are added or removed from the data/input image directory, affecting only the newly added or removed images.

<p align="center">
<img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme_search_refresh_button.gif" height="200">
</p>
