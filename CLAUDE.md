# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

StaffPlan Redux is a Rails 8.1 application for staff planning and project management. It's a rewrite of the original StaffPlan service, focusing on collaborative work planning where team members can propose projects and track their time.

## Key Commands

### Development Server
```bash
bin/dev                 # Starts Postgres (bin/services), then Rails server, Tailwind CSS watcher, SolidQueue jobs, and Stripe webhook listener
bin/rails server        # Start just the Rails server on port 3000
bin/services            # Start local Postgres: Apple `container` on Apple silicon if installed, else docker-compose.yml's db
bin/services port       # Print the localhost port Postgres is published on (config/database.yml reads it)
```

### Testing
```bash
bin/rails test                              # Run all Minitest tests
bin/rails test:system                       # Run browser tests (headless Chrome; HEADFUL=1 to watch)
bin/rails test test/controllers/file.rb    # Run specific test file
bin/rails test test/controllers/file.rb:8  # Run test at specific line
bundle exec rubocop                         # Run Rubocop linter
bundle exec rubocop -a                      # Auto-fix Rubocop violations
```

### Database
```bash
bin/rails db:migrate        # Run pending migrations
bin/rails db:seed          # Seed database with test data
bin/rails db:setup         # Create, migrate, and seed database
bin/rails console          # Open Rails console
```

### Asset Management
```bash
bin/rails tailwindcss:build    # Build Tailwind CSS
bin/rails tailwindcss:watch    # Watch and rebuild Tailwind CSS
bin/rails assets:precompile    # Precompile all assets
```

## Architecture Overview

### Authentication & Authorization
- Uses **Passwordless** gem for authentication (no passwords, email-based login)
- SessionsController extends Passwordless::SessionsController
- Test users: owner@acme.co, admin@acme.co, member@acme.co

### Core Domain Models
- **User**: Can belong to multiple companies via Membership
- **Company**: Has many users, projects, and clients
- **Assignment**: Links users to projects with status (proposed/active/archived/completed)
- **WorkWeek**: Tracks estimated and actual hours per week for assignments
- **Project**: Belongs to client, has assignments and work weeks
- **Client**: Belongs to company, has projects

### View Components
Located in `app/components/`, using ViewComponent gem:
- `StaffPlan::AssignmentComponent`: Displays user assignments with 26-week timeline
- Components use unpersisted WorkWeek objects for empty weeks in the timeline

### Background Jobs
- Uses **SolidQueue** for job processing
- Stripe webhook processing handled asynchronously

### Billing Integration
- **Stripe** integration for subscriptions
- Webhooks endpoint: /webhooks/stripe
- Customer portal and billing managed through Stripe

### Testing Approach
- **Minitest** for testing (recently converted from RSpec)
- Factory Bot for test data generation
- VCR for recording external API interactions
- Test files use standard Minitest syntax, not RSpec-style

### Code Style
- Rubocop with custom configuration in .rubocop.yml
- Rails Omakase styling guidelines
- ViewComponent for encapsulated UI components
- Avoid adding comments unless specifically requested

## Important Patterns

### Null Object Pattern
WorkWeek objects are created but not persisted when displaying empty weeks in the timeline, allowing uniform handling of existing and non-existing data.

### Testing Gotchas
- Use `ActionController::TestCase` for controller tests that need the `tests` method
- Integration tests should use path helpers (e.g., `registrations_path`) not symbols
- Avoid RSpec-style syntax (describe/it) - use Minitest's `test` blocks
- System tests need built CSS: run `bin/rails tailwindcss:build` first
- Tests need `config/credentials/test.key` (or `RAILS_MASTER_KEY`); without it registration-related tests error
- Don't include `ViewComponent::SystemTestHelpers` in system tests: it overrides Capybara's `page`

### Rails-specific Considerations
- Using Rails 8.1 with Ruby 4.0 (exact versions in `Gemfile.lock` and `.ruby-version`)
- PostgreSQL database; locally it runs in Apple's `container` runtime (falling back to Docker Compose), managed by `bin/services`: a `postgres` container on localhost:5432 shared with other local apps
- Each linked git worktree has its own databases (`staffplan_redux_development-<worktree>` etc., named by `config/worktree.rb`). Remove a worktree with `wt remove`, whose pre-remove hook drops them; if you remove one any other way, first run `bin/rails db:drop_worktree` in it
- Tailwind CSS for styling
- ImportMaps for JavaScript (no Webpack/Node build step)
- Turbo and Stimulus for interactivity

## Environment Setup Notes
- Stripe setup required for full functionality (see README for details)
- Docker setup available for UI-only development
- Letter Opener Web at /letter_opener in development for viewing emails
- Uses .env files for local environment variables (via dotenv-rails)
