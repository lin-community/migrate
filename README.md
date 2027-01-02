# migrate

[中文文档](README.zh-CN.md)

A **zero-dependency**, 100% pure-Lin database rolling migration engine for `Lin 0.22.0` (`>=0.22.0`) with native `@Embed("migrations/**/*.sql") core.embed.Fs` support, immutable SHA-256 checksums, multi-replica distributed locking, dirty-state self-lock protection, and zero-downtime rolling-deployment DDL static linting.

## Features

- **Dual Source Loading (`core.embed.Fs` + Disk Directory)**:
  - `LoadFromEmbedFs(fs, dialect)` reads compile-time `.rodata` SQL files with zero OS/FS syscalls (portable to `native`, `x86_64-linux`, `wasm32-wasi`, and `js-none`).
  - `LoadFromDir(dirPath, dialect)` (`@When(BuildTarget.HAS_FS)`) recursively loads local migration files while rejecting symlinks, path traversal (`..`), duplicates, and orphan `.down.sql` files.
  - Supports common `NNNN_slug.up.sql` / `NNNN_slug.down.sql` pairs plus dialect-specific overrides (`postgres/`, `mysql/`, `lindb/`, `sqlite/`).
- **Quote, Comment, Dollar-Quote & Directive-Aware SQL Splitter (`SplitSqlStatements`)**:
  - Correctly handles `'...'` (`''`/`\'`), `"..."`, MySQL backticks, PostgreSQL `$$...$$` and `$tag$...$tag$`, `--` line comments, nested `/* ... */` comments, and `-- +migrate StatementBegin` / `-- +migrate StatementEnd` blocks without splitting semicolons inside bodies.
- **Zero-Downtime Rolling-Deployment DDL Linter (`CheckRollingSafety`)**:
  - Detects rolling-release hazards with exact line numbers and Expand-and-Contract remediation advice:
    - `ROLL001`: `DROP TABLE`
    - `ROLL002`: `ALTER TABLE ... DROP COLUMN`
    - `ROLL003`: `RENAME COLUMN` / `RENAME TABLE`
    - `ROLL004`: `ALTER COLUMN ... TYPE` / `MODIFY COLUMN`
    - `ROLL005`: `ADD COLUMN ... NOT NULL` without `DEFAULT`
    - `ROLL006`: PostgreSQL `CREATE [UNIQUE] INDEX` without `CONCURRENTLY`
  - Supports audited waivers via `-- migrate:allow-unsafe-rolling reason=<explanation>`.
- **Multi-Replica Distributed Locking & Immutable State Table (`_rail_migrations`)**:
  - Dialect-native locks: PostgreSQL `pg_advisory_lock`, MySQL `GET_LOCK`, and atomic TTL lease table `_rail_migration_lock` for `LinDb` / `Sqlite`.
  - Pure-Lin DIP `MigrationExecutor` trait plugs cleanly into `lindb`, `postgres`, `mysql`, `sqlite`, or `db.Database`.
  - Constant-time SHA-256 checksum verification (`VerifyChecksums`), dirty-state lockout (`DirtyDatabase` + explicit `ForceClean`), `MigrateUp`, `MigrateUpSteps`, `MigrateDown`, `Status`, and `DryRun`.

## Installation

```toml
[dependencies]
"lin-community/migrate" = "0.1.4"
```

## Quick Start

```lin
import core.embed
import migrate

@Embed("migrations/**/*.sql")
const MIGRATIONS: embed.Fs

pub fun RunMigrations[E](var exec: E) -> migrate.MigrateReport ! migrate.MigrateError
	where E: migrate.MigrationExecutor {
	let migs = try migrate.LoadFromEmbedFs(MIGRATIONS, exec.Dialect())
	var cfg = migrate.RunnerConfig.Default("pod-api-1")
	cfg.enforceRollingSafety = true
	let runner = try migrate.MigrationRunner.New(cfg, migs)
	runner.MigrateUp(var exec)
}
```

## Benchmarks

Measured on `aarch64-macos` with `Lin 0.22.0` (`lin bench --opt speed --time 100ms --samples 3 .`) on `0.1.4`:

| Benchmark | Median (`0.1.4`) | Throughput | Memory / Allocs |
|---|---|---|---|
| `BenchLoadEmbedFsMigrations` | **`8.4 us`** | **`74.0 MB/s`** | `1.9 KB / 15 allocs` |
| `BenchSplitSqlStatements` | **`1.8 us`** | **`230.4 MB/s`** | `173 B / 2 allocs` |
| `BenchCheckRollingSafety` | **`3.4 us`** | **`83.6 MB/s`** | `368 B / 2 allocs` |
| `BenchMigrateUpMock` | **`12.6 us`** | **`49.4 MB/s`** | `3.5 KB / 26 allocs` |

## Cross-Platform Parity

Verified bit-identical SHA-256 checksums, statement counts, rolling-safety diagnostics, and migration execution logs across `native`, `wasm32-wasi`, and `js-none` (`node v24`), with zero `unsafe`, zero FFI, and `0` warnings under `--deny-warnings`.

## License

Apache-2.0 — see [LICENSE](LICENSE).
