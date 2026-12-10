# frozen_string_literal: true

StrongMigrations.start_after = 20260921120000

# Keep at the lowest Postgres major the migrations run on. Stage and prod RDS are both Postgres 17.
StrongMigrations.target_version = 17

StrongMigrations.lock_timeout = 10.seconds
StrongMigrations.statement_timeout = 1.hour
# A concurrent index build those timeouts cancel leaves an INVALID index behind. This drops it when the
# migration runs again, so add_index rebuilds it instead of if_not_exists skipping it.
StrongMigrations.remove_invalid_indexes = true
StrongMigrations.auto_analyze = true
