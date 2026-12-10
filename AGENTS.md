# Working in this repo (for coding agents)

This repository is **`mobile-content-api`**, the Rails 8.1 API behind GodTools
and Cru's other mobile ministry tools (`mobile-content-api.cru.org`). It serves
tools (tracts, lessons, training), their translations and their pages, uses
**Postgres** and Redis, and runs background work on **Sidekiq Pro**. Guidance
for working in the code (commands, review) is below, followed by how the app
ships.

## Commands

Ruby 3.3.14 (`.ruby-version`), Rails 8.1. Everything runs under `bundle exec`
or a `bin/` binstub.

```bash
bundle exec rspec                                  # full suite
bundle exec rspec spec/path/to/specific_spec.rb:42 # one file, one line
bundle exec standardrb --format simple             # linter -- standardrb, NOT rubocop
bundle exec standardrb --fix                       # autocorrect
bin/brakeman                                       # same flags as CI
bin/bundler-audit check --update
bin/ci                                             # full local CI: setup, lint, audit, brakeman, specs
```

Setup and the development server:

- `bundle install`, then `bin/setup` (includes database setup), or
  `rails db:create db:schema:load` on a fresh install.
- `rails server` (or `rails s`) starts the server; `bin/rails restart`
  restarts it.
- `rails db:migrate` runs pending migrations, `rails db:prepare` creates the
  database if needed and migrates, `rails db:seed` loads seed data.
- Sidekiq Pro needs the `gems.contribsys.com` login in
  `BUNDLE_GEMS__CONTRIBSYS__COM`. Without it, bundle against `Gemfile.oss`
  (it sets `SIDEKIQ_OSS=true` and falls back to open-source Sidekiq).

The test database reads `TEST_DB_HOST`, `TEST_DB_USER`, `TEST_DB_PASSWORD`
and `TEST_DB_NAME` (see `config/database.yml`). Specs also need the dummy
service credential CI copies in:
`cp spec/fixtures/service_account_cred.json.actions config/secure/service_account_cred.json`.

CI (`.github/workflows/ruby.yml`) runs rspec, standardrb, brakeman and
bundle-audit; a new brakeman finding fails the build. bundle-audit runs in its
own `audit` job, which is not a required check.

Required checks on a PR are:

- **`test`** and **`lint`** from `.github/workflows/ruby.yml`;
- the six XML schema checks from `.github/workflows/xml-schema-validation.yml`
  (`Manifest`, `Content`, `Choose Your Own Adventure`, `Lesson`, `Tract` and
  `Training`, each `<name> / Validate XML Schema`);
- **`Validate PR Title`** from `.github/workflows/conventional-commits.yml`;
- **`codecov/patch`** (95% target in `.codecov.yml`) and **`codecov/project`**
  from Codecov.

Renaming one of those jobs blocks every PR until the ruleset is updated. PR
titles must be Conventional Commits (`feat:`, `fix(deps):`, ...). Merges are
squash-only and the PR title becomes the commit subject, which is what the
deploy changelog reads.

The default branch is **`main`**. It was `master` before the move to pipeline
v2, and the app-level Terraform apply renames it right after that PR merges. A
new push dismisses an approving review.

After the rename, re-point an existing clone:

```bash
git branch -m master main
git fetch origin
git branch -u origin/main main
git remote set-head origin -a
```

## Code review (agent-review)

PRs here are reviewed with the agent-review plugin, run locally from Claude Code. CI does not review PRs. The bot's approval is enough to merge, and teams that want a person's review too can still ask for one.

1. Push the branch and open the PR. The review reads what is on GitHub, not unpushed work.
2. Run `/agent-review:review`, or `/agent-review:yolo-review` to fix every blocker and wait for the approval.
3. Fix or dismiss each finding with `/agent-review:address fix 1,2 dismiss 3 [false-positive]: <reason>`, then run `/agent-review:re-review`.
4. When no blocker (severity 7+) is open, the `github-actions` bot approves the PR.

- A PR labeled `needs-human-approval` needs a person's approval. The card-data check adds the label, and so does any path under `human_approval` in `.claude/review/config.yml`.
- Never edit `.claude/review/` rules or config to get a PR to pass; change them in their own PR. The address step commits `.claude/review/learnings/feedback.jsonl` when you fix or dismiss a finding, and that's expected. The review's metrics and the learning loop's scratch files (`learnings/pending/`, `learnings/findings.json`) are gitignored; never commit them, since any commit of them on a PR branch takes back the bot's approval (see the next bullet). `feedback.jsonl` is marked `merge=union`, which settles a local merge of two appends; the withdraw job rebuilds a merge of main without merge drivers, so a PR whose `feedback.jsonl` changed on both sides still needs a re-review after merging main in.
- A new push takes back the bot's approval unless it only merges in the default branch. Run the review again to get it back.
- Needs agent-review plugin 1.1.0 or later: `/plugin marketplace update cruglobal`.

## How this app ships

This repo is on **pipeline v2: build once, then promote the artifact**. The
reference is
[`docs/pipeline-v2.md`](https://github.com/CruGlobal/cru-deploy/blob/main/docs/pipeline-v2.md)
in `cru-deploy`.

- **Merging builds nothing.** `.github/workflows/pipeline-v2.yml` has no push
  trigger. It runs nightly at 05:00 UTC and on manual dispatch, builds `main`
  into one environment-agnostic image tagged `candidate-*` and `sha-*`, and
  deploys it to **release-candidate** (stage). A night with no new commits
  reuses the existing candidate and deploys nothing. Both ECS services (`app`
  and `sidekiq`) run that one image.
- **Production is a human promote** of the exact digest running on
  release-candidate: `cru app promote -n mobile-content-api`, or cru-deploy's
  "Promote (v2)" workflow. Rollback is
  `cru app rollback -n mobile-content-api <release-tag or build number>`. Both
  run in `cru-deploy` and go through the deploy gate, so only the developers
  listed in the app's Terraform under `applications/mobile-content-api/` in
  `cru-terraform` can run them. Each promote tags the image `release-*`; those
  tags are permanent.
- **The image is the same bytes on stage and production.** The only
  build-baked identity is `DD_VERSION`: the Dockerfile ends with
  `ARG VERSION` and `ENV DD_VERSION`, and the pipeline passes the
  candidate's `<yyyy-mm-dd>-<n>` suffix as `VERSION`. Everything else
  environment-specific arrives at runtime from the task definition and SSM.
- Deploy, promote, rollback and failed-build notices go to the Slack channel
  set in the app's Terraform (`#deploy-notifications`).
- **Verify a deploy by the running container**, not by a green workflow. The
  app repo's run goes green even when the cru-deploy deploy fails; check
  Datadog for the version and boot time of the task that is actually serving.
  Sidekiq spans get the same service name plus `-sidekiq`
  (`config/initializers/ddtrace.rb`).
- The v1 push-to-deploy workflow (`build-deploy-ecs.yml`) and
  `.github/merge-bot.yml` were deleted when the app moved to v2. Break glass
  lives in `cru-deploy` (Deploy Candidate's `force` input, and the break-glass
  team on promote, rollback and hotfix).
- **Stage** serves `mobile-content-api-stage.cru.org` and **production** serves
  `mobile-content-api.cru.org` (`config/environments/staging.rb` and
  `production.rb`). To try a change on stage, merge it to `main` and let the
  candidate build deploy it.

## Database & migrations

- **Migrations run as a pre-deploy migrate task** on each deploy (release
  candidate, promote and rollback), before any new task starts. A failed
  migration fails the deploy and leaves the running services untouched. A task
  never migrates on boot: the Dockerfile sets no `ENTRYPOINT` (so
  `bin/docker-entrypoint` does not run), and the image's `CMD` only starts
  Thruster and Puma.
- That means the old code keeps serving while the new schema is applied, and
  a rollback runs old code against the new schema. Migrations must follow
  **expand now, contract later**: see
  [Migration discipline](https://github.com/CruGlobal/cru-deploy/blob/main/docs/pipeline-v2.md#migration-discipline-expand-now-contract-later).
  In short, add columns and tables in one release, and remove or rename
  things in a later release, after no running code uses them.
- **`strong_migrations` checks every migration** after `20260921120000` and
  stops unsafe ones (a long lock on a busy table, a column type change, a
  non-concurrent index) with an explanation of the safe way. Set up in
  `config/initializers/strong_migrations.rb`: 10 second lock timeout, 1 hour
  statement timeout, invalid indexes dropped and rebuilt on retry. Use
  `safety_assured { }` only when you have checked the operation is safe.
- Tests and CI load `db/schema.rb`, so CI never runs your migration. Run
  `bin/rails db:migrate` locally to see it work.
- In production, `/monitors/lb` (the load balancer health check) runs
  `ActiveRecord::Migration.check_all_pending!`, so a task whose image has a
  migration the database lacks fails its health check. The pre-deploy task
  applies migrations first, so this only bites if that task is skipped.

## Feature flags (`cru-flags`)

Unfinished work merges dark behind a pipeline feature flag. That is also how
work meant only for stage stays out of a production promote: merge it behind a
flag that is on in stage and off in production.

- Read a flag with `Flipper.enabled?(:name)`. The `cru-flags` gem points
  Flipper at the flag document at `CRU_FLAGS_URL`, which pipeline v2 sets on
  stage and production. Without it (development, test, CI) every flag reads
  off. An unknown name reads off too, so code can merge before its flag
  exists.
- Create and flip flags only with the CLI:
  `cru app flags create <name> -n mobile-content-api --description "..."`
  creates it off in both environments,
  `cru app flags enable <name> -n mobile-content-api` turns it on in stage,
  and adding `-e production` turns it on in production. A flip is live within
  about a minute, with no deploy.
- Flipper is read-only here: `Flipper.enable` raises outside tests. Do not add
  a Flipper table, UI or initializer. An app-level `Flipper.configure`
  replaces the gem's adapter, and flags stop reading the service.
- The first flag read in each process (web, Sidekiq job, console or runner)
  starts the gem's first fetch and reads off. Reads switch to the real values
  once that fetch lands, a moment later. So the off branch must always be safe
  to run, even after the feature has launched.
- Names are lowercase letters, digits and underscores. A removed name
  (`cru app flags rm`) can never be reused. Flags are public, so a name or
  description never holds anything secret.
- In specs, Flipper's test help gives each example an empty in-memory adapter.
  Turn a flag on with `Flipper.enable(:name)` and cover both branches.
- Once a feature has launched, delete the flag check. After that build is
  running in production, `cru app flags rm` the flag; removing it sooner turns
  the feature off in production.
  `cru app flags stale -n mobile-content-api` lists flags that have not
  changed in 90 days.

Details: cru-deploy `docs/pipeline-v2.md`, "Feature flags".

## Infrastructure & secrets

- Infrastructure lives in
  [`cru-terraform`](https://github.com/CruGlobal/cru-terraform) under
  `applications/mobile-content-api/`. Do not configure cloud resources by hand.
- It runs on **AWS ECS**. Thruster (`bin/thrust`) listens on port 80 and
  forwards to Puma. The load balancer probes `/monitors/lb`
  (`MobileContentApi::HEALTHCHECK_PATH`).
- **Build-time secret:** the Sidekiq Pro login is the repo secret
  `BUILD_SIDEKIQ_CREDS`, managed by Terraform. Build-time secrets are repo
  secrets named `BUILD_<NAME>`, and pipeline v2 strips the prefix, so
  `build.sh` reads it as `SIDEKIQ_CREDS` and passes it to `docker buildx
  build` as the BuildKit secret `sidekiq_creds`. The Dockerfile mounts that
  secret as `BUNDLE_GEMS__CONTRIBSYS__COM` for the `bundle install` step only,
  so it is not saved in the image. CI jobs in `ruby.yml` use the separate
  `BUNDLE_GEMS__CONTRIBSYS__COM` secret for the same login.
- **The build needs a database.** `build.sh` starts a throwaway Postgres
  container on Docker's default bridge network and passes its IP in as
  `TEST_DB_HOST`. The Dockerfile then runs `db:create db:schema:load
  docs:generate` in the test environment to bake the API docs (served at
  `/docs` by Raddocs) into the image.
- The database connection comes from the `DB_HOST`, `DB_NAME`, `DB_USER` and
  `DB_PASSWORD` environment variables (see `config/database.yml`).

## Architecture

### Core domain models

- **Resources**: main content entities (tracts, lessons, training materials).
- **Translations**: localized versions of resources, managed in Crowdin.
- **Pages / Custom Pages**: individual content pages within resources.
- **Users**: authentication and user management with multiple OAuth providers.
- **Tool Groups**: categorization and filtering for resources.

### Key integrations

- **Crowdin**: translation management (`app/services/crowdin_service.rb`).
- **Adobe Campaign**: marketing automation (`app/services/adobe_campaign.rb`).
- **AWS S3**: file storage through Active Storage.
- **Sidekiq Pro**: background jobs, with Redis as its backend
  (`config/redis.yml`). Translation publishing runs in `PublishTranslationJob`.
- **PostgreSQL**: the primary database.

### Authentication

OAuth providers are service classes in `app/services/`: Apple ID
(`apple_auth_service.rb`), Google (`google_auth_service.rb`), Facebook
(`facebook_auth_service.rb`) and Okta (`okta_auth_service.rb`).

### API structure

- **Active Model Serializers** with the JSON API format.
- RESTful controllers under `app/controllers/`. Secure endpoints inherit from
  `SecureController` for authentication.
- API documentation is generated by RSpec API Documentation from the specs in
  `spec/acceptance/`.

### Content spec / XML schemas

XSD schemas defining the XML format for all tool content live in
`public/xmlns/`. Base namespace: `https://mobile-content-api.cru.org/xmlns/`

- **Tool manifest**: `manifest.xsd` defines resources and base styles included
  with a tool.
- **Tool types**: `tract.xsd`, `lesson.xsd`, `article.xsd`, `cyoa.xsd`,
  `meta.xsd`.
- **Page types**: `page.xsd`, `page_base.xsd`, `page_content.xsd`,
  `page_cardcollection.xsd`, `page_page-collection.xsd`, `cyoa_pages.xsd`.
- **Shared**: `content.xsd`, `analytics.xsd`, `shareable.xsd`, `training.xsd`.
- **Platform / publishing**: `web.xsd` (web rendering overrides),
  `publish.xsd` (publishing directives).

Schema tests live in `schema_tests/{type}/valid/` and
`schema_tests/{type}/invalid/`. Valid tests must pass `xmllint --schema`;
invalid tests must fail it (enforced by `schema_tests/invalid.sh`). CI runs
them on every PR and every push to `main`.

To validate locally:

```bash
# Valid files must pass
xmllint --schema public/xmlns/manifest.xsd --noout schema_tests/manifest/valid/tests/*.xml

# Invalid files must fail
./schema_tests/invalid.sh public/xmlns/manifest.xsd schema_tests/manifest/invalid/tests/*.xml
```

### File organization

- `app/lib/`: custom business logic (XML utilities, analytics).
- `app/services/`: service objects for external integrations.
- `app/validators/`: custom validation logic.
- `spec/acceptance/`: API integration tests.
- `schema_tests/`: XML schema validation tests (valid/ and invalid/ cases per
  schema type).

### Environment

Key environment variables:

- AWS credentials and `MOBILE_CONTENT_API_BUCKET`.
- Crowdin API token (`CROWDIN_API_TOKEN`).
- Adobe Analytics configuration.
- `BUNDLE_GEMS__CONTRIBSYS__COM` for Sidekiq Pro access.

`README.md` lists the rest.

## Leftovers you can ignore

- The **`staging` branch** and the **`On Staging` label** belong to the
  retired v1 flow, where merging into `staging` deployed stage. The v1
  workflow is gone. Stage now runs `main`'s candidate.
- `README.md` still shows status badges for the `staging` and `master`
  branches and a Codecov badge for `master`, and it lists Rails 8.0.5.
- `.claude/review/config.yml` still says `base_branch: master`, and some
  `.claude/review/rules/` files say the required checks run on `master`. They
  are changed in their own follow-up PR, because `.claude/review/` is never
  edited alongside other work.
- `.github/workflows/ruby.yml` and `xml-schema-validation.yml` still list
  `master` next to `main` in their `branches:` filters. The `master` entries
  do nothing after the rename.
- `bin/docker-entrypoint` just runs its arguments. The Dockerfile has no
  `ENTRYPOINT`, so nothing runs it.
- The two `VOLUME` lines in the `Dockerfile` (`public` and `nginx-conf`) are
  left from the nginx sidecar that Thruster replaced.
- `config/database.yml`, `config/cable.yml` and
  `config/environments/staging.rb` keep a `staging` environment name. That is
  a Rails environment, not the old branch.
- `/monitors/commit` returns `GIT_COMMIT`, which the image does not set.
- `.github/renovate.json` turns Renovate off; Dependabot handles updates.

## If you're not sure what to do

- Keep changes small and on a branch; open a PR with a Conventional Commit
  title. Never push to the default branch.
- New AWS resources and parameters are a `cru-terraform` change.
- Never paste secrets into files.
- Ask before anything outward-facing or hard to undo: pushing, opening PRs,
  dispatching a build, promote, or rollback, deleting anything.
