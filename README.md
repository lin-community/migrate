# migrate

[中文文档](README.zh-CN.md)

A **zero-dependency**, 100% pure-Lin database rolling migration engine with native Lin 0.22 `@Embed("migrations/**/*.sql") core.embed.Fs` support, immutable SHA-256 checksums, multi-replica distributed locking, dirty-state self-lock protection, and zero-downtime rolling-deployment DDL static linting.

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

## Benchmarks (`lin bench --samples 5 --compare p3_base .`)

Measured on `aarch64-macos` with `lin 0.22.0-dev` (`--opt speed`):

| Benchmark | Baseline (`p3_base`) | Optimized | Delta | Throughput | Memory / Allocs |
|---|---|---|---|---|---|
| `BenchLoadEmbedFsMigrations` | `13.8 us` (`7.5 KB / 56`) | **`11.0 us`** | **`-20.1%`** | **`56.3 MB/s`** | `6.3 KB / 28 allocs` |
| `BenchSplitSqlStatements` | `3.3 us` (`708 B / 7`) | **`2.6 us`** | **`-22.1%`** | **`160.4 MB/s`** | `641 B / 6 allocs` |
| `BenchCheckRollingSafety` | `11.9 us` (`5.0 KB / 82`) | **`3.9 us`** | **`-67.2%`** | **`73.4 MB/s`** | `3.4 KB / 5 allocs` |
| `BenchMigrateUpMock` | `26.9 us` (`11.5 KB / 131`) | **`23.5 us`** | **`-12.6%`** | **`26.3 MB/s`** | `9.5 KB / 113 allocs` |

## Cross-Platform Parity

Verified bit-identical SHA-256 checksums, statement counts, rolling-safety diagnostics, and migration execution logs across `native`, `wasm32-wasi`, and `js-none` (`node v24`), with zero `unsafe`, zero FFI, and `0` warnings under `--deny-warnings`.

## License

Apache-2.0 — see [LICENSE](LICENSE).
