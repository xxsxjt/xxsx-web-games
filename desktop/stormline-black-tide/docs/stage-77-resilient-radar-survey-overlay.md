# 阶段 77 / v0.2.43：韧性雷达测绘叠层（mode=feature）

可选的 `tide_survey` 快照残缺时，雷达不再直接索引缺失字段或沿用上一帧测站。`StormRadar.survey_view()` 是只读呈现边界：缺少整个块为「测绘 · 无快照」，块存在但不可用为「测绘 · 数据不完整」，有效为「测绘 · 可用」。三种状态在原雷达区域显示，不新增操作或存档。

测站必须是非空 Array 且每项为有限 Vector2；radius 必须是有限正数，completed 必须是 0 到测站数之间的整数数值，progress 必须是 0 到 1 的有限数值。拒绝 bool、字符串、null、错误容器、残缺嵌套字典、NaN／无穷及会溢出的测站几何。可选 speed_limit 缺失时保留有效雷达几何，HUD 明示取样条件不可用；存在却类型错误、非有限或非正时整块不可用。任何必需字段缺失都不猜测半径、进度或测站。

有效块深复制且保留原字段顺序和数值类型；图心、图幅、比例、站序、站圈、完成勾号及进度弧沿用原算法。`chart_geometry()`、`project_snapshot()` 与实际绘制消费同一规则；不可用测站不影响图幅。港口、搜索区、礁圈、船／已锁定舱、拖缆、图外提示及公开航点投影保持原语义，未锁定舱继续不公开。

HUD 的取样进度、距离与提示，以及 world 的站标显隐使用相同只读验证。Main 仅在真实运行／暂停航次公开测绘块，终局、返坞、重读及丢失 active 状态时清除；暂停使用当前冻结快照，恢复有效快照后重建当前信息。快玩三合同不产生测绘块。Sim／Catalog／Damage／State／Store／Records／Review、v1 档案、合同、经济与成绩／sidecar 未修改，没有推进模拟、补全模型字段或写入玩家档案。

## 定向验证

新增两个入口，runner 末尾追加注册，原注册及执行逻辑保留；既有测试文件不删除、不改写或削弱。

- `stage77_resilient_radar_survey`：继承完整 world/radar 套件；新增 **701 项**，合计 **1588 项／0 失败／0 引擎诊断**。独立旧算法期望核对有效图幅字节；覆盖缺字段、错误类型、空站表、非有限及溢出、重复投影、输入所有权、深复制和前一有效快照清理。
- `stage77_resilient_radar_survey_app`：真实 MainScene／State／Store／HUD／world；新增 **409 项**，合计 **2457 项／0 失败／0 引擎诊断**。仅故障输入使用 Sim 子类覆盖公开 snapshot，其余模拟和存储保持真实。覆盖无效／有效切换、暂停不推进、active 丢失、放弃返坞、控制器重读、替换航次及三个快玩合同选择／重开；完整原两种改装六部署旅程、12 次实际保存交付、14 次取样及失败／中断／冲突场景继续执行。
- 两入口合计 **4045 项／0 失败／0 引擎诊断**，退出码均为 0；新增计数已包含于各自合计，不重复累计。Python runner 原 **7 个测试通过**。

官方 Godot **4.3.stable.official.77dcf97d8**，headless／Dummy，显式 `--log-file` 使用 `/tmp` 下 `.txt`，隔离 profile；没有工作区 `.log`／`.tmp`。最终证据 `/tmp/stage77-resume-final/summary.json` 已读回：`passed=true`、`sources_unchanged=true`、`unexpected_player_files=[]`、`full_regression=false`。运行前后源码指纹一致，隔离 profile 没有意外玩家档案。

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage77_resilient_radar_survey --suite stage77_resilient_radar_survey_app --evidence-dir /tmp/stage77-resume-final
TMPDIR=/tmp python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

续作首次应用运行发现新夹具在原生容器布局前捕获像素图幅，以及将健康船坞没有的 reload 按钮当作可点击入口。修正为先等待布局，并经已有控制器动作真实重读后，两个入口重新运行通过；保留全部旧测试和新增断言。失败运行不算通过证据，也不增加覆盖计数。所有修改文本为 UTF-8 LF，无隐形格式水印；任务计划只追加当前阶段，历史阶段记录保留。

## 集成边界

当前 **90 个脚本注册／92 个默认检查**唯一且入口齐全。权威全量断言下界 **159425** 保留，不以定向结果拼接冒称全量通过；完整集成仍须实际执行全部注册检查零失败／零引擎诊断且满足该下界及任何更高已测基线。全量回归和独立 headless editor 导入本轮未执行。

未启动图形客户端、桌面自动化或真人试玩，未生成 PCK／EXE／ZIP、构建或部署网页，也未发布二进制。遵照本轮隔离任务限制，未使用 Git、访问父目录或同步远端；源码同步和远端读回均未执行。此记录不代表真人验收或游戏整体完工。
