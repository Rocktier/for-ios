# App Group 内 SwiftData Store 迁移方案（1.3 交互式 Widget 的前置）

> 生成：2026-12-04。状态：**方案 + 可测部分已落码，切换开关待真机验证后再开**。
> 关联：`docs/plans/2026-12-03-deeplog-v1.3-benchmark-roadmap.md` 第一节「桌面交互」。

## 一、为什么要动

桌面组件里的 `Button(intent:)` 触发的 AppIntent **在 widget 扩展进程里执行**。
扩展和 App 各有各的沙盒：`Persistence.makeContainer()` 现在用默认 URL（App 容器内），
扩展打开会得到一个**自己的空库**，写进去的会话 App 永远看不到。

所以「桌面原地 Start/Pause」不是换个按钮，前置是让两边的 SwiftData store 落在同一个
App Group 目录里。同理，ControlWidget（iOS 18）也卡在这一层。

## 二、现状

- `Sources/DeeplogApp/Persistence.swift` → `Persistence.makeContainer()`
  - `ModelConfiguration(schema:isStoredInMemoryOnly:cloudKitDatabase: .automatic)`
  - 失败降级 `.none`，再失败 `fatalError`
- App Group `group.com.rocktier.deeplog` 已分配（widget 主题镜像与快照已在用）
- 线上已有真实用户数据（1.0 / 1.1 / 1.2 三代），**迁移不能丢数据**

## 三、方案对比

| 方案 | 做法 | 优点 | 代价 |
|---|---|---|---|
| A. 主库迁到 App Group | store 放 `group.com.rocktier.deeplog`，App 与扩展同库 | 语义最干净；intent 可直接读写 | 需迁移存量数据；CloudKit 与 App Group 组合要在真机验 |
| B. 扩展写「待办队列」 | 扩展只写 App Group 里的 intent 队列，App 下次前台时套用 | 不动主库，零迁移风险 | 时间戳要对齐（按点击时刻回填）；App 未打开时组件状态与真实库不一致；实现更绕 |
| C. 保持深链 | 组件点击拉起 App | 无风险 | 不是「原地」，Google 对标项做不成 |

**选 A**，但拆成两步：先落「可机器验的迁移工具」，再在真机验证后打开开关。
B 作为 A 上线后若 CloudKit + App Group 出问题的退路（保留深链入口即可退回 C）。

## 四、迁移算法（`StoreMigrator`）

前置事实：SwiftData 底层是 SQLite，一个库最多三个文件：`default.store`、
`default.store-wal`、`default.store-shm`。

```
migrateIfNeeded(source: URL, destination: URL) -> Outcome
 1. 若 destination 已存在且非空 → .alreadyMigrated（幂等，直接返回）
 2. 若 source 不存在 → .nothingToMigrate（新装用户）
 3. 在 destination 目录内创建临时名 <name>.migrating
 4. 逐个复制 source 及其 -wal / -shm（存在才复制）
 5. 复制完成后把临时名 rename 成正式名（同目录 rename 是原子的）
 6. **source 原地保留**，改名为 <name>.pre-migration-<unix ts>（回滚用，不删）
 7. 任一步抛错 → 清理临时文件，返回 .failed(error)，源文件不动
```

要点：

- **复制 + rename，不是 move**：中途崩溃时源库仍完整，最多留下临时文件。
- **幂等**：重跑时 destination 已在 → 直接成功。
- **回滚**：把 `<name>.pre-migration-*` 改回原名即可；文档写明这一步，不写代码自动化。
- **不做版本比较**：我们只做位置迁移，不做 schema 迁移，所以不需要比对表结构。

## 五、切换步骤（真机验证时执行）

1. 合并 `StoreMigrator`（已落码，DataTests 覆盖）。
2. `Persistence.makeContainer()` 增加 App Group 分支：
   `ModelConfiguration(groupContainer: .identifier("group.com.rocktier.deeplog"), cloudKitDatabase: .automatic)`。
3. 启动时先 `migrateIfNeeded`，再建容器；失败则**退回旧位置**并记 `lastError`，不 fatalError。
4. 打开 widget 的 `Button(intent:)`，intent 改成写同一库。
5. 真机验证清单：
   - 老用户升级后记录一条不少（条数 + 最近一条时间戳）
   - 新建会话在 App 与组件之间实时一致
   - CloudKit 同步仍工作（另一台设备能看到）
   - 卸载重装后 App Group 库被清、云同步能拉回
6. 全绿后再上 ControlWidget。

## 六、测试矩阵

| 场景 | 断言 | 归属 |
|---|---|---|
| 新装（无旧库） | `.nothingToMigrate`，不创建文件 | DataTests ✅ |
| 老库 → 新位置 | 三个文件字节一致；源改名保留 | DataTests ✅ |
| 已迁移过再跑 | `.alreadyMigrated`，不重复复制 | DataTests ✅ |
| 只有主文件、无 wal/shm | 迁移成功，不生成空 sidecar | DataTests ✅ |
| 复制中途失败 | 源文件不动，目标无残留 | DataTests ✅（注入只读目录） |
| 真机升级 / CloudKit / 双端一致 | 见第五节清单 | **待真机** |
