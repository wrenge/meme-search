# A Meme Search Engine built to self-host in Python, Ruby, and Docker

[![Discord](https://img.shields.io/badge/Discord-Join%20Server-7289da?style=flat&logo=discord&logoColor=white)](https://discord.gg/7xsxU4ZG6A)

Use AI to index your memes by their content and text, making them easily retrievable for your meme warfare pleasures.

By default, processing from image-to-text extraction, to vector embedding, to search is performed locally. You can also use an OpenAI-compatible vision API for description generation while keeping embeddings and search local.

  <p align="center">
    <img src="https://github.com/user-attachments/assets/0529764f-a009-4e17-8947-63c7c96075a5"
  alt="meme-search-2.0-demo">
  </p>
  
This repository contains code, a walkthrough notebook, and apps for indexing, searching, and easily retrieving your memes based on semantic search of their content and text.

A table of contents for the remainder of this README:

- [Meme search](#meme-search)

  - [Features](#features)
  - [Requirements](#requirements)
  - [Installation instructions](#installation-instructions)
  - [Time to first generation / downloading models](#time-to-first-generation--downloading-models)
  - [Index your memes](#index-your-memes)
  - [Custom app port](#custom-app-port)
  - [Building the app locally with Docker](#building-the-app-locally-with-docker)
  - [Running tests](#running-tests)
- [Discord server](#discord-server)
- [Optional multi-user mode](#optional-multi-user-mode)
- [Changelog](#changelog)
- [Feature requests and contributing](#feature-requests-and-contributing)


## Meme search

### Features

<p align="center">
  <div style="display: grid; grid-template-columns: repeat(2, 1fr); gap: 10px;">
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-pro-search-example.gif" height="225">
      <figcaption>Search</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-pro-edit-example.gif" height="225">
      <figcaption>Edit</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-pro-filters-example.gif" height="225">
      <figcaption>Filter</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-generate-example.gif" height="225">
      <figcaption>Generate</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-2.0-bulk.gif" height="225">
      <figcaption>Bulk Generation</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-2.0-dark-mode.gif" height="225">
      <figcaption>Dark Mode</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-2.0-rescan.png" height="225">
      <figcaption>Rescan</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-2.0-rescan-show.png" height="225">
      <figcaption>Rescan Status</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-2.0-rescan-options.png" height="225">
      <figcaption>Rescan Options</figcaption>
    </figure>
    <figure>
      <img align="center" src="https://github.com/neonwatty/readme_gifs/blob/main/uploads-trimmed.gif" height="225">
      <figcaption>Drag-and-Drop Upload</figcaption>
    </figure>
  </div>
</p>

Features of Meme Search include:

1. **Multiple Image-to-Text Models**

   Choose the right size image to text model for your needs / resources - from small (~200 Million parameters) to large (~2 Billion parameters).

   Current available image-to-text models for Meme Search include the following, starting with the default model:

   - [Florence-2-base](https://huggingface.co/microsoft/Florence-2-base) - a popular series of small vision language models built by Microsoft, including a 250 Million (base) and a 700 Million (large) parameter variant. \*This is the default model used in Meme Search\*.
   - [Florence-2-large](https://huggingface.co/microsoft/Florence-2-large) - the 700 Million parameter vision language model variant of the Florence-2 series
   - [SmolVLM-256](https://huggingface.co/collections/HuggingFaceTB/smolvlm-256m-and-500m-6791fafc5bb0ab8acc960fb0) - a 256 Million parameter vision language model built by Hugging Face
   - [SmolVLM-500](https://huggingface.co/collections/HuggingFaceTB/smolvlm-256m-and-500m-6791fafc5bb0ab8acc960fb0) - a 500 Million parameter vision language model built by Hugging Face
   - [Moondream2](https://huggingface.co/vikhyatk/moondream2) - a 2 Billion parameter vision language model used for image captioning / extracting image text
   - [Moondream2-INT8](https://huggingface.co/vikhyatk/moondream2) - INT8 quantized version of Moondream2 for memory-constrained hardware. Reduces memory from ~5GB to ~1.5-2GB with minimal quality loss. Ideal for CPU-only machines.

2. **Auto-Generate Meme Descriptions**

   Target specific memes for auto-description generation (instead of applying to your entire directory).

3. **Manual Meme Description Editing**

   Edit or add descriptions manually for better search results, no need to wait for auto-generation if you don't want to.

4. **Tags**

   Create, edit, and assign tags to memes for better organization and search filtering.

5. **Fast Vector Search**

   Powered by Postgres and pgvector, enjoy faster keyword and vector searches with streamlined database transactions.

6. **Directory Paths**

   Organize your memes across multiple subdirectories—no need to store everything in one folder.

7. **New Organizational Tools**

   Filter by tags, directory paths, and description embeddings, plus toggle between keyword and vector search for more control.

8. **Bulk Description Generation**

   Generate descriptions for multiple memes at once for faster indexing.

9. **Dark Mode**

   Toggle between light and dark themes for comfortable viewing in any environment.

10. **Directory Rescan**

   Automatically detect and index new memes added to your directories.

11. **Drag-and-Drop Upload**

   Upload memes directly through the web interface with drag-and-drop and clipboard paste support. Files are stored in the `direct-uploads` directory (configurable via Docker volume mount) and automatically scanned for indexing. Supports JPG, PNG, and WEBP formats with bulk upload (up to 50 files), real-time progress tracking, and automatic duplicate filename handling.

### Requirements

**For Docker deployment** (recommended):
- Docker and Docker Compose

**For local development**:
- Ruby 3.4.2
- Rails 8.0.4
- Python 3.12
- Node.js 20 LTS
- PostgreSQL 17 with pgvector extension

We recommend using [mise](https://mise.jdx.dev/) for managing Ruby, Python, and Node.js versions. See [CLAUDE.md](CLAUDE.md) for detailed setup instructions.

### Installation instructions

To start up the app pull this repository and start the server cluster with docker-compose

```sh
docker compose up
```

This pulls and starts containers for the app, database, Solid Queue job worker, and local auto description generator. The app itself will run on port `3000` and is available at

```sh
http://localhost:3000
```

The Compose files store app data in local bind-mounted directories so upgrades keep using the same files:

- `./meme_search/db_data/meme-search-db` for Postgres data
- `./meme_search/direct-uploads` for drag-and-drop uploads
- `./meme_search/db_data/image_to_text_generator` for generator queue data
- `./meme_search/models` for model downloads

Most Docker installations create missing bind-mount directories automatically. Some Docker frontends, including Synology Container Manager, require the directories to exist before startup.
Compose also runs a short setup container at startup to make the upload directory writable by the non-root Rails containers, so the configured upload path may be owned by UID/GID `1000` after the first run.

If you want these persistent files visible on a NAS path, set the storage path variables in `.env` or directly in your Compose UI:

```sh
MEME_SEARCH_DB_PATH=/volume1/docker/meme-search/db
MEME_SEARCH_DIRECT_UPLOADS_PATH=/volume1/docker/meme-search/direct-uploads
MEME_SEARCH_GENERATOR_DB_PATH=/volume1/docker/meme-search/image-to-text-db
MEME_SEARCH_MODELS_PATH=/volume1/docker/meme-search/models
```

For Docker frontends that require bind-mount directories to exist first, create them before starting:

```sh
mkdir -p ./meme_search/db_data/meme-search-db ./meme_search/direct-uploads ./meme_search/db_data/image_to_text_generator ./meme_search/models
mkdir -p /volume1/docker/meme-search/db /volume1/docker/meme-search/direct-uploads /volume1/docker/meme-search/image-to-text-db /volume1/docker/meme-search/models
```

To start the app alone pull the repo and cd into the `meme_search/meme_search/meme_search_app`. Once there execute the following to start the app in development mode

```sh
./bin/dev
```

When doing this ensure you have an available Postgres instance running locally on port `5432`.

**Note Linux users:** you may need to add the following `extra_hosts` to your `meme_search` service for inter-container communication

```sh
extra_hosts:
    - "host.docker.internal:host-gateway"
```

### Time to first generation / downloading models

The first auto generation of description of a meme takes longer than average, as image-to-text model weights are downloaded and cached. Subsequent generations are faster.

You can download additional models in the settings tab of the app.

### Description generation providers

Meme Search supports two providers for automatic meme descriptions:

- `IMAGE_DESCRIPTION_PROVIDER=local` uses the bundled Python `image_to_text_generator` service. This is the default and keeps description generation local.
- `IMAGE_DESCRIPTION_PROVIDER=openai` calls an OpenAI-compatible `/chat/completions` vision API directly from Rails. In this mode the Python generator service is not required.

OpenAI-compatible descriptions are normalized to the app's description length limit before saving. Bulk generation queues durable Solid Queue background jobs for external providers so the web request does not wait on one API request per image.

For OpenAI-compatible mode, set these environment variables in your `.env` file:

```sh
IMAGE_DESCRIPTION_PROVIDER=openai
OPENAI_API_BASE_URL=https://api.openai.com/v1
OPENAI_API_KEY=your_api_key
OPENAI_VISION_MODEL=gpt-4o-mini
```

Then start Rails, the Solid Queue worker, and the database without the Python generator:

```sh
docker compose -f docker-compose.yml -f docker-compose.openai.yml up meme_search meme_search_jobs meme_search_db
```

To smoke-test a real OpenAI-compatible call before starting a bulk run, run this from the Rails app directory:

```sh
cd meme_search/meme_search_app
OPENAI_API_KEY=your_api_key mise exec -- bin/smoke_openai_description
```

The smoke test uses the first indexed sample image that exists under `public/memes`, runs the same job/provider path as background generation, and rolls back database changes after the API call succeeds.

For local inference mode, keep the default `docker compose up` command so the `image_to_text_generator` service starts and can access the same meme volumes as Rails.

For the tested Ollama setup, use `qwen3.5:9b` with Ollama 0.40.19. Set `OPENAI_VISION_MODEL=qwen3.5:9b`, `OPENAI_API_BASE_URL=http://<ollama-host>:11434/v1`, `OPENAI_API_KEY=ollama`, and `OLLAMA_NATIVE_VISION=1` in both Rails services. The native adapter uses the Russian and English caption prompt and disables thinking. It includes a Russian and English Tesseract OCR hint when available. Existing descriptions can be refreshed using bulk description generation.

### Vector search and ranking

The `snippets` channel groups matching vectors by image before applying the result limit. The best snippet distance represents each image. It reuses existing vectors for the configured model.

Set `MEME_SEARCH_RANKING_CONFIG` to the path of a JSON file shared by Rails and the jobs worker. [The example configuration](search-config/ranking.json) defines the following independent options.

| Setting | Behavior |
| --- | --- |
| `vectors` | Declares each vector by name with its dimensionality and optional storage. Set `vector` on each vector-backed channel or reranker to reference that name. |
| `hybrid.enabled` | Runs all configured channels in parallel and combines their results with equal-weight Reciprocal Rank Fusion. When disabled or only one channel is configured, search uses the first channel directly. Defaults to false. |
| `hybrid.depth` | Number of images retrieved per channel. Defaults to 10. |
| `reranking.enabled` | Enables ColBERT-style mLateOn reranking for the first candidates. Defaults to false. |
| `reranking.depth` | Maximum number of candidates reranked. Defaults to 10. |

The example lists `sentence-transformers/LaBSE` first with `input: snippets` and `vector: labse_snippets`. That vector declares 768 dimensions and `storage: image_embeddings` to reuse existing LaBSE embeddings. If the existing table contains vectors of a different size, Rails reports the mismatch at startup and preserves those rows. Supplemental vectors use `search_ranking_documents` by default. The mLateOn dimension is the size of each token vector.

LaBSE and `bm25` also accept `description` for the whole description or `comma_tokens` to split at commas. LaBSE embeds each nonempty comma-separated entry independently and uses the best match per image. BM25 ranks text directly. Rails loads the in-process model from the channel list. Installations without ranking JSON continue to use their existing embedding model setup. Restart Rails and its jobs worker after changing the in-process model or vector dimensions.

Use `google/siglip2-base-patch16-224` with `picture` to match text queries against the original image. The `litert-community/mLateOn` reranker uses `description`. Supply a pinned revision for both and point `inference_url` at the internal inference service. IaC uses `runtime: inference` to identify retrieval channels that need that service.

For a local build, edit a copy of the example JSON and set `MEME_SEARCH_RANKING_CONFIG_DIR` to the directory containing the copy, named `ranking.json`. Start the stack with the search overlay and run the backfill:

```sh
docker compose -f docker-compose-local-build.yml -f docker-compose.search.yml --profile search-inference up -d --build
docker compose -f docker-compose-local-build.yml -f docker-compose.search.yml exec meme_search_jobs bin/rails search_ranking:backfill
```

The inference profile is needed for SigLIP and mLateOn. The first backfill downloads the pinned models and indexes existing images for the enabled channels. New images and description edits queue updates automatically. Rerun the backfill to retry failed images, or set `FORCE=1` to refresh all enabled indexes, including images whose files were replaced in place. If inference is unavailable, search can return the remaining first-stage results or keep their order.

### Index your memes

You can index your memes by creating your own descriptions, or by generating descriptions automatically, as illustrated below.

<img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-generate-example.gif" height="225">

To start indexing your own memes, first adjust the [compose file](https://github.com/neonwatty/meme-search/blob/main/docker-compose.yml) by adding `volume` mount to the `meme_search` and `image_to_text_generator` services to properly connect your local meme subdirectory to the app.

For example, if suppose (one of your) meme directories was called `new_memes` and was located at the following path on your machine: `/local/path/to/my/memes/new_memes`.

To properly mount this subdirectory to the `meme_search` service adjust the `volumes` portion of its configuration to the following:

```yaml
volumes:
  - ./meme_search/memes/:/app/public/memes # <-- example meme directory from the repository
  - /local/path/to/my/memes/new_memes/:/rails/public/memes/new_memes # <-- personal meme collection - must be placed inside /rails/public/memes in the container
```

Note: your `new_memes` directory must be mounted internally in the `/rails/public/memes` directory, as shown above.

To properly mount this same subdirectory to the `image_to_text_generator` service adjust the `volumes` portion of its configuration to the following:

```yaml
volumes:
  - ./meme_search/memes/:/app/public/memes # <-- example meme directory from the repository
  - /local/path/to/my/memes/new_memes/:/app/public/memes/new_memes # <-- personal meme collection - must be placed inside /app/public/memes in the container
...
```

Note: your `new_memes` directory must be mounted internally in the `/app/public/memes` directory, as shown above.

If you are concerned about the application altering your existing meme library, as a precaution you can make the mount read only by adding "ro" to the volume line as follows:

```yaml
volumes:
  - ./meme_search/memes/:/app/public/memes # <-- example meme directory from the repository
  - /local/path/to/my/memes/new_memes/:/app/public/memes/new_memes:ro
...
```

Now restart the app, and register the `new_memes` via the UX by traversing to the `settings -> paths -> create new` as illustrated below.  Type in `new_memes` in the field provided and press `enter`.

<img align="center" src="https://github.com/jermwatt/readme_gifs/blob/main/meme-search-add-new-memes.webp" height="225">

Once registered in the app, your memes are ready for indexing / tagging / etc.,!

### Model downloads

The image-to-text models used to auto generate descriptions for your memes are all open source, and vary in size.

### Custom app port

Easily customize the app's port to more easily use the it with tools like [Unraid](https://unraid.net/?srsltid=AfmBOorvWvSZbCHKnqdR__AcllotnsLR6did_FhAaNfUowqqU2IprD1v) or [Portainer](https://www.portainer.io/), or because you already have services running on the default `meme_search` app port `3000`.

To customize the main app port create a `.env` file locally in the root of the directory. In this file you can define the following custom environment variables which define how the app, image to text generator, and database are accessed. These values are:

```sh
APP_PORT= # the port for the app - defaults to 3000
```

This value is automatically detected and loaded into each service via the Compose files. The Postgres service is only exposed on Docker's internal network, so app containers always talk to it at `meme-search-db:5432`.

### Building the app locally with Docker

**Docker images are built manually only** - there are no automated CI builds on releases or tags.

To build the app - including all services defined in the `docker-compose.yml` file - locally run the local compose file at your terminal as

```sh
docker compose -f docker-compose-local-build.yml up --build
```

For multi-platform builds (AMD64 + ARM64) and pushing to GitHub Container Registry, use the local build script:

```sh
bash scripts/build_and_push.sh
```

This will build the docker images for the app, database, and auto description generator, and start the app at `http://localhost:3000`.

### Running tests

To run tests locally pull the repo and cd into the `meme_search/meme_search/meme_search_app` directory. Install the required gems as

```sh
bundle install
```

Tests can then be run as

```sh
bash run_tests.sh
```

When doing this ensure you have an available Postgres instance running locally on port `5432`.

Run linting tests on the `/app` subdirectory as

```sh
rubocop app
```

to ensure the code is clean and well formatted.

#### Running CI Locally (Optional)

You can run the complete GitHub Actions CI workflow locally using [act](https://github.com/nektos/act):

```bash
# Install act (macOS)
brew install act

# Run all CI jobs
act --container-architecture linux/amd64 -P ubuntu-latest=catthehacker/ubuntu:act-latest

# Run specific job
act -j pro_app_unit_tests --container-architecture linux/amd64 -P ubuntu-latest=catthehacker/ubuntu:act-latest
```

This validates your changes match CI before pushing to GitHub.

#### Docker E2E Tests (Local Validation Only)

**Docker E2E tests validate the complete microservices stack** (Rails + Python + PostgreSQL) in isolated Docker containers. These tests run against fresh Docker builds and test cross-service communication, webhooks, and production-like deployment.

**Current Status**: 6/7 smoke tests passing (85% coverage) - see `playwright-docker/README.md` for details

```bash
# Run all Docker E2E tests
npm run test:e2e:docker

# Run with UI mode (recommended for debugging)
npm run test:e2e:docker:ui
```

**What these tests cover**:
- Complete image processing pipeline (Rails → Python → Rails webhooks)
- Vector search with embedding generation
- Keyword search functionality
- Concurrent processing and job queueing
- Embedding refresh operations

**Important**: These tests **DO NOT run in CI** due to Docker build time (~10-15 minutes) and resource requirements. **Contributors MUST run these tests locally** before submitting PRs that affect:
- Docker configurations
- Cross-service communication
- Image-to-text generation workflow
- Embedding generation

See `playwright-docker/README.md` for comprehensive documentation.

## Discord server

Join our Discord server [![Discord](https://img.shields.io/badge/Discord-Join%20Server-7289da?style=flat&logo=discord&logoColor=white)](https://discord.gg/7xsxU4ZG6A) to discuss new features, bug fixes, and other open source projects (like [ytgify](https://chromewebstore.google.com/detail/ytgify/dnljofakogbecppbkmnoffppkfdmpfje) - a browser extension for clipping GIFs from YouTube right from the YT Player!).

## Changelog

Meme Search is under active development! See the `CHANGELOG.md` in this repo for a record of the most recent changes.

## Feature requests and contributing

Feature requests and contributions are welcome!

See [the discussion section of this repository](https://github.com/neonwatty/meme_search/discussions) for suggested enhancements to contribute to / weight in on!

Please see `CONTRIBUTING.md` for some boilerplate ground rules for contributing.

Below is a nice diagram of the repo [generated using gitdiagram](https://github.com/ahmedkhaleel2004/gitdiagram), laying out its main components and interactions.

```mermaid
flowchart TD
    %% Global Entities
    User["User"]:::user

    %% Docker & Compose Orchestration
    Docker["Docker & Compose Orchestration"]:::docker

    %% Main Services
    Rails["Rails Meme Search Application"]:::rails
    Python["Image-to-Text Generator (Python)"]:::python
    DB["PostgreSQL Database (with pgvector)"]:::database

    %% Shared File Volumes Subgraph
    subgraph "Shared Meme Files"
        PublicMemes["Public Memes"]:::volume
        MemeDir["Meme Directory"]:::volume
    end

    %% Interactions
    User -->|"interaction"| Rails
    Rails -->|"DBQueryUpdate"| DB
    Rails -->|"APIRequest"| Python
    Python -->|"APIResponse"| Rails

    %% Volume Access
    Rails ---|"VolumeMountAccess"| PublicMemes
    Python ---|"VolumeMountAccess"| MemeDir

    %% Docker Orchestration Links
    Docker ---|"orchestrates"| Rails
    Docker ---|"orchestrates"| Python
    Docker ---|"orchestrates"| DB

    %% Click Events
    click Rails "https://github.com/neonwatty/meme-search/tree/main/meme_search/meme_search_app"
    click Python "https://github.com/neonwatty/meme-search/tree/main/meme_search/image_to_text_generator"
    click DB "https://github.com/neonwatty/meme-search/blob/main/meme_search/meme_search_app/config/database.yml"
    click Docker "https://github.com/neonwatty/meme-search/blob/main/docker-compose.yml"
    click PublicMemes "https://github.com/neonwatty/meme-search/tree/main/meme_search/meme_search_app/public/memes"
    click MemeDir "https://github.com/neonwatty/meme-search/tree/main/meme_search/memes"

    %% Styles
    classDef user fill:#fceabb,stroke:#d79b00,stroke-width:2px;
    classDef rails fill:#c8e6c9,stroke:#388e3c,stroke-width:2px;
    classDef python fill:#bbdefb,stroke:#1976d2,stroke-width:2px;
    classDef database fill:#ffe082,stroke:#f9a825,stroke-width:2px,stroke-dasharray: 5 5;
    classDef docker fill:#d1c4e9,stroke:#673ab7,stroke-width:2px,stroke-dasharray: 3 3;
    classDef volume fill:#ffcdd2,stroke:#e53935,stroke-width:2px,stroke-dasharray: 2 2;
```
## Optional multi-user mode

Multi-user mode uses OpenID Connect and an administrator-managed email allowlist.
An admin creates each account, assigns its email and role, and enables it
before the first sign-in. Meme Search matches the ID token's `email` claim
case-insensitively. Sign-in never creates an account.

Set these variables for the fork's local-build Compose configuration:

| Variable | Value |
| --- | --- |
| `MEME_SEARCH_MULTI_USER` | `true` |
| `MEME_SEARCH_RAILS_MEDIA_PATH` | `/rails/storage/memes` |
| `APP_BIND_ADDRESS` | `127.0.0.1` when an HTTPS reverse proxy runs on the Docker host |
| `SECRET_KEY_BASE` | A persistent random secret, for example the output of `openssl rand -hex 64` |
| `MEME_SEARCH_OAUTH_ISSUER` | The HTTPS issuer or its full `/.well-known/openid-configuration` URL |
| `MEME_SEARCH_OAUTH_CLIENT_ID` and `MEME_SEARCH_OAUTH_CLIENT_SECRET` | Credentials for a confidential OpenID Connect client |
| `MEME_SEARCH_OAUTH_REDIRECT_URI` | The exact public HTTPS URL ending in `/auth/oidc/callback`, registered with the provider |

For Synology DSM, enable OIDC in SSO Server, create a dedicated OIDC application,
and copy its Well-known URL and application credentials. For Keycloak, use the
realm issuer and enable Client authentication and Standard flow.

Use a trusted issuer whose email claims are controlled by administrators or a
trusted directory. The provider must return the email in the ID token. Meme
Search uses the `email` claim and ignores `email_verified`.

Back up the database and existing media before changing modes. Update any
custom Rails mounts for both the web and worker containers to use
`/rails/storage/memes` instead of `/rails/public/memes`. Keep the generator's
mount paths and source directories as they are. Configure HTTPS before sign-in.

```sh
docker compose -f docker-compose-local-build.yml up -d --build
docker compose -f docker-compose-local-build.yml exec -e EMAIL=owner@example.com meme_search bin/rails multi_user:bootstrap
```

Bootstrap approves the first admin and assigns the existing directories and
tags to their private library. Multi-user mode uses the same pages as
single-user mode (memes, search, upload, settings) and shows each user only
their own library. It adds sign-in, **Albums** and **Users**.

Roles are `readonly`, `upload`, and `admin`:

- `readonly` users browse and search memes in albums shared with them.
- `upload` users also upload, edit, tag and describe their own memes, manage
  their own tags, rescan their directories and create albums.
- `admin` users also add directories and assign them to a user, change the
  description model and provider, and manage users.

On **Users**, open a user's details to change their role, disable them, or
remove them. Removing a user either transfers their directories, memes,
albums and tags to another user, or deletes that content and their uploaded
files. Directories that an admin assigned stay on disk.

Album owners can grant RO or RW per approved email. RW allows a user with
upload permission to contribute their own memes and remove album items.
Removing an album item leaves the original in its owner's library. Add a meme
to an album from its details page. On **All memes** and **Search memes**, the
**Show** / **Search in** filter limits results to your memes, your albums, or
your albums and shared albums.

To keep the bot upload endpoint active, set `MEME_SEARCH_API_TOKEN` and
`MEME_SEARCH_BOT_UPLOAD_EMAIL` to an approved upload-capable account.
Keep media outside any reverse proxy document root. To return to single-user
mode, restore the pre-migration database and storage configuration.
