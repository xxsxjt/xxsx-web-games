# 阶段 76 / v0.2.42：航次复盘通知记账稳定化（mode=stabilization）

`src/voyage_review.gd` 将普通 `observe()` 与同刻 `_reconcile_terminal()` 重复的通知新鲜度、整数跳号与游标推进收为一个小型私有 helper `_advance_notification()`。输入是调用点已经规范化的可选 event ID，返回是否推进；普通观察保留返回值作为原碰撞门。合同、远征令牌、时序与通知校验仍在记账和所有测量变更之前；拒绝输入不消耗 ID。`begin()` 独立初始化基线，`clear()` 与重开仍清除游标及锁存跳号。

原 `_event_id_after()` 逐字保留：int64 同类型比较不转 float；同类型浮点严格递增；数值相等但类型不同的 int／float 可推进观察器。跳号只在原整数到整数且差值大于 1 时锁存，不由浮点差值、类型切换或 signed zero 制造。缺失／null／无效可选 ID 继续规范化为 null；普通非碰撞样本仍可接受，碰撞输入仍按原验证拒绝。

回放使用另一条原规则：同刻不同编码身份必须严格数值递增；混合类型数值相等或正负零不同编码不能开启新组。没有将观察器比较器接入回放。`_replay_order_reason()`、标量编码、schema `stormline-voyage-events/1`、规范 payload、指纹、拒绝原因及优先级、16 条保留／最初 4 条、标签与深复制边界不变。Sim／State／Store／Catalog／Damage、三合同、v1 档案、损管启用、经济、成绩／sidecar、待存／重试、HUD／界面不改，没有新增玩法或持久字段。

## 独立回归与范围

新增 `tests/stage76_review_notification_cursor_test.gd` 直接继承 SceneTree，通过 begin／observe／终局协调／clear／view 验证行为，不调用新 helper，也不继承旧套件。显式期望覆盖缺失／null／无效可选 ID、非碰撞消费游标后的碰撞、连续／跳号／重复／下降整数、分数、双向等值混合类型、正负零、int64 上限相邻值、拒绝后下一个合法 ID、错误身份／时间／损坏通知、成败终局／重投／bootstrap／重开。核验真实保留 ID 字节、碰撞计数、测量、输入所有权、嵌套 view 隔离和固定规范 payload／独立 SHA-256 夹具。

仅七个允许路径变更：生产文件、新测试、runner、本文、计划末尾、README 当前阶段及版本配置。既有测试文件不得更改；历史文档保留，计划只追加。runner 保留所有原注册和顺序，末尾仅增加一个唯一且存在的 Stage76 路径，运行逻辑不变。所有变更文本为 UTF-8 LF，无隐藏格式水印。

审计列出的 Stage76 runtime 生成物在本轮开始时不存在。临时保留核验及运行证据只放在既有忽略规则覆盖的 `tools/runtime/stage76-review-notification-cursor-stabilization/`；记录结果后全部清除，不留下 `.before`、summary、引擎输出或新增忽略规则。

## 定向验证

本轮遵守最多两个 Godot 脚本限制，选择新增 Stage76 与原 Stage75 规则入口（后者执行完整原 Stage64 矩阵）。原 Stage75 应用及 Stage69 入口保留，尚未在本轮重跑。官方 Godot 4.3 Compatibility 项目通过既有 runner 使用 headless／Dummy、显式 `--log-file`、隔离用户 profile，日志后缀为 `.txt`，没有工作区 `.log`／`.tmp`。

在项目根目录执行：

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage75_terminal_replay_event_identity --suite stage76_review_notification_cursor --evidence-dir "$PWD/tools/runtime/stage76-review-notification-cursor-stabilization/targeted"
TMPDIR=/tmp python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

官方引擎 **4.3.stable.official.77dcf97d8** 实测结果：

- Stage75 规则：**9436 项／0 失败／0 引擎诊断**，含其原 Stage64 矩阵。打印的 8704 项 Stage75 additions 已包含于 9436，不重复累计。
- 新 Stage76 独立入口：**1191 项／0 失败／0 引擎诊断**，无继承计数。
- 两入口共 **10627 项／0 失败／0 引擎诊断**，退出码均为 0；不是全量实测。
- Python runner：**7 个测试通过**。最终 targeted summary 为 passed=true、sources_unchanged=true、unexpected_player_files=[]、full_regression=false，源码运行前后逐项指纹一致，隔离 profile 没有意外玩家档案。
- 保留核验：**96 个原测试文件与 87 个历史文档逐字节不变**；原 task-plan 是精确前缀。88 个脚本注册唯一且文件齐全，原 87 项顺序保留，只追加 Stage76，runner 其余字节不变。生产 begin、终局记载、view、全部 replay／编码／校验及原 freshness 比较器逐字节保留；改动文本 UTF-8 LF 且无不可见格式水印。

运行证据曾位于上述 targeted 目录，经读回 summary 和两个输出、记录结果并完成保留检查后已清理，未将生成物留作交付。此次没有失败的 Godot 开发重跑，也没有把重复断言算作新增覆盖。

## 集成与交付边界

权威断言下界为 **158234**，保留任何更高已测基线，不降低检查要求。指令提供的 Stage75 **89/89 检查、158234 断言**是继承证据；其口径为原 87 个脚本加 import／smoke_tool。新增注册后为 88 个脚本、90 个默认检查，但尚未全量执行。全量集成仍须实际执行全部注册检查零失败／零引擎诊断并确认总断言至少 158234。本轮定向及继承值不相加冒称全量通过。

完整回归、Stage75 应用及 Stage69 重跑、独立 headless editor 导入仍待集成；未经本轮执行的验证明确保留为未测。未启动图形客户端／真人试玩、桌面自动化、PCK／EXE／ZIP 导出、网页构建／部署或对外发布。遵照本轮限制，没有 Git、父目录访问、远端同步或读回；源码同步未执行。本记录不代表完整阶段验收或整体游戏完成。
