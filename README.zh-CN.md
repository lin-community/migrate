# migrate

[English README](README.md)

**零外部依赖**、100% 纯 Lin 实现的生产级数据库滚动迁移引擎，原生支持 Lin 0.22 `@Embed("migrations/**/*.sql") core.embed.Fs` 编译期零 GC 嵌入、SHA-256 不可变校验和、多副本分布式迁移锁、脏状态自锁保护与零停机滚动发布 DDL 静态安检。

## 核心能力

- **双源加载（`core.embed.Fs` + 磁盘目录）**：
  - `LoadFromEmbedFs(fs, dialect)` 直接读取 `.rodata` 编译期嵌入 SQL，零文件系统调用，无缝运行于 `native`、`x86_64-linux`、`wasm32-wasi` 与 `js-none`。
  - `LoadFromDir(dirPath, dialect)`（`@When(BuildTarget.HAS_FS)`）支持本地目录递归加载，严格拦截符号链接、路径穿越（`..`）、重复版本号与孤立 `.down.sql`。
  - 支持通用 `NNNN_slug.up.sql` / `NNNN_slug.down.sql` 以及按方言子目录覆盖（`postgres/`、`mysql/`、`lindb/`、`sqlite/`）。
- **语法感知 SQL 语句拆分器（`SplitSqlStatements`）**：
  - 完整处理单引号（`''`/`\'`）、双引号标识符、MySQL 反引号、PostgreSQL `$$...$$` 与 `$tag$...$tag$`、单行 `--` 注释、嵌套 `/* ... */` 块注释，以及 `-- +migrate StatementBegin` / `-- +migrate StatementEnd` 原始块，绝不误拆字符串或函数体内的 `;`。
- **零停机滚动发布 DDL 静态安检（`CheckRollingSafety`）**：
  - 精准检出破坏双版本滚动发布的危险 DDL，输出规则码、行号与 Expand-and-Contract 整改建议：
    - `ROLL001`：`DROP TABLE`
    - `ROLL002`：`ALTER TABLE ... DROP COLUMN`
    - `ROLL003`：`RENAME COLUMN` / `RENAME TABLE`
    - `ROLL004`：`ALTER COLUMN ... TYPE` / `MODIFY COLUMN`
    - `ROLL005`：`ADD COLUMN ... NOT NULL` 且无 `DEFAULT`
    - `ROLL006`：PostgreSQL `CREATE [UNIQUE] INDEX` 未加 `CONCURRENTLY`
  - 支持带审计留痕的显式豁免注释：`-- migrate:allow-unsafe-rolling reason=<原因>`。
- **多副本分布式迁移锁与状态表（`_rail_migrations`）**：
  - 按方言生成原生并发锁：PostgreSQL `pg_advisory_lock`、MySQL `GET_LOCK`、`LinDb`/`Sqlite` 原子租约表 `_rail_migration_lock`（含 TTL 防死锁）。
  - 纯 Lin DIP `MigrationExecutor` Trait，零外部依赖即可无缝对接 `lindb`、`postgres`、`mysql`、`sqlite` 与 `db.Database`。
  - 恒定时间 SHA-256 篡改检测（`VerifyChecksums`）、脏状态自锁（`DirtyDatabase` + 显式 `ForceClean`）、`MigrateUp`、`MigrateUpSteps`、`MigrateDown`、`Status` 与 `DryRun`。

## 快速上手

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

## 基准测试（`lin bench --samples 5 --compare p3_base .`）

测试环境：`aarch64-macos`，`lin 0.22.0-dev`（`--opt speed`）：

| 基准项 | 优化前（`p3_base`） | 优化后 | 耗时变化 | 吞吐量 | 内存 / 分配次数 |
|---|---|---|---|---|---|
| `BenchLoadEmbedFsMigrations` | `13.8 us`（`7.5 KB / 56`） | **`11.0 us`** | **`-20.1%`** | **`56.3 MB/s`** | `6.3 KB / 28 allocs` |
| `BenchSplitSqlStatements` | `3.3 us`（`708 B / 7`） | **`2.6 us`** | **`-22.1%`** | **`160.4 MB/s`** | `641 B / 6 allocs` |
| `BenchCheckRollingSafety` | `11.9 us`（`5.0 KB / 82`） | **`3.9 us`** | **`-67.2%`** | **`73.4 MB/s`** | `3.4 KB / 5 allocs` |
| `BenchMigrateUpMock` | `26.9 us`（`11.5 KB / 131`） | **`23.5 us`** | **`-12.6%`** | **`26.3 MB/s`** | `9.5 KB / 113 allocs` |

## 跨平台一致性

已在 `native`、`wasm32-wasi` 与 `js-none`（`node v24`）三端验证 SHA-256 校验和、语句拆分、滚动发布安检与完整迁移执行输出字节级完全一致，零 `unsafe`、零 FFI，跨目标 `--deny-warnings` 全部 `0` 告警。

## 许可证

Apache-2.0，详见 [LICENSE](LICENSE)。
