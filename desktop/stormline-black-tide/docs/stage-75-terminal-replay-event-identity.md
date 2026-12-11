# 阶段 75 / v0.2.41：终局回放事件身份（mode=feature）

修复已接受的同刻终局协调在回放中被误判为 `same_tick` 的边界：上一条公开观测与终局使用同一模拟时刻、终局具有更大的有效通知 ID 时，二者是独立观测组，按原插入顺序保留并可确定性回放。成功和失败终局使用同一规则。

## 实现与兼容

唯一生产逻辑变更在 `src/voyage_review.gd` 的纯排序校验 `_replay_order_reason`。字段、种类／evidence、标签、时间和 ID 的原校验先执行；时间倒退或前项已经终局仍优先返回 `chronology`。同刻相邻事件的编码 ID 不同时，仅双方均为有效数字且后项严格增大才开启下一观测组；不排序、合并或补造事件。缺失 ID、数值相等但 int／float 表示不同、有符号零差异及倒退 ID 均不能开启新组。

同一编码 ID 的组内仍按原 KINDS 展示序排列，相邻重复、逆序、双碰撞和过载／回额定互斥对仍拒绝为 `same_tick`。不同的递增 ID 可以在同刻再次出现同种事件或上述两种观测；真正重复的事件不能借时间相同而绕过身份校验。后续时间上的既有状态边沿可携带原通知 ID，原兼容规则保留。

`observe()` 的严格递增时刻门、显式终局协调、终局锁定、合同／远征隔离、损失／用时测量和 bootstrap 行为未改。账本仍最多 16 条、保留最初 4 条；schema `stormline-voyage-events/1`、标量编码、字段顺序、规范 payload 与 SHA-256 计算不变，既有合法账本的规范字节不变。`view()` 和 `replay()` 保持深复制、拒绝原子性及原展示文本。

没有改动 Main、Sim、State、Store、HUD、经济、成绩／sidecar、三合同、v1 档案或损管启用规则。`project.godot` 更新为 0.2.41；README 指向本记录。`tools/regression.py` 仅在原顺序末尾注册两个有实际入口的新套件。Python 探针测试的临时目录优先使用 `/tmp`，避免隔离 worker 在项目父目录创建夹具，原路径防护断言保留。

## 定向验证

官方 Godot **4.3.stable.official.77dcf97d8**，headless／Dummy，原 selected-suite runner 使用显式 `--log-file` 和隔离 profile；引擎输出扩展名为 `.txt`，证据与夹具位于 `/tmp`。最终证据：`/tmp/stage75-terminal-replay-final/summary.json`。

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage75_terminal_replay_event_identity --suite stage75_terminal_replay_event_identity_app --evidence-dir /tmp/stage75-terminal-replay-final
python3 -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -v
```

- `stage75_terminal_replay_event_identity_test.gd`：**9436 项／0 失败**，含完整 Stage64 原矩阵 732 项及新增 **8704** 项。覆盖成功／失败、同刻多组、重复／倒退、组内互斥、可选 ID、整数／分数／大数时间、接近 int64 上限的 ID、损坏标量、字段拒绝优先级；Array、旧包装、规范对象和 JSON 输入均核验原子拒绝、输入不变、深复制、payload／指纹与往返。观察器生命周期覆盖 legacy／损管令牌、严格普通 observe、显式终局、bootstrap、清理与重开。
- `stage75_terminal_replay_event_identity_app_test.gd`：**2957 项／0 失败**，含原真实终局／参考场景及新增 **207** 项。真实 MainScene／State／Store 旅程走自然成功／失败、旧无损管／显式损管、捕获拒绝重试、保存失败重试及冲突。边界夹具仅给 review 的输入副本添加同刻较早身份的非终局观测，不改模拟或结算；该夹具不冒称自然模拟会在同刻发布两次通知。重复呈现与终局投递核验 review、pending、参考、航段、State、档案、成绩／sidecar 和模拟快照不变。
- 两入口合计 **12393 项／0 失败／0 引擎诊断**，均退出 0；新增断言 **8911** 项。Python 工具单测 **12 项通过**。最终 summary 的源码指纹与当前生产／测试源码逐项一致，隔离 profile 无意外玩家文件。继承断言、重复运行及首次失败开发轮不重复计为新增覆盖。

Stage64 一条「不同 ID 一律拒绝」预期改为较新 ID 的新组通过；Stage69 原同刻终局身份冲突预期改为合法递增身份通过，原循环与断言保留。开始时的 94 个测试文件全部保留，除上述两个预期更新外逐字节不变，没有删除、重命名或移除函数。86 个历史文档 SHA-256 不变，计划原 106490 字节为精确前缀。85 项原脚本注册原序保留，末尾仅追加两个入口，现 87 项且唯一、文件齐全。修改／新增的 11 个文本文件为 UTF-8 LF，无不可见格式水印；最终定向证据的 128 个源码指纹均与当前文件一致。

## 集成与交付边界

本轮仅定向验证，未运行完整回归或独立 editor 导入。完整集成仍须实测所有注册套件零失败／零引擎诊断，且总 QA 断言 **>=137137**，保留更高已测基线；本轮 12393 项不能与继承基线相加冒称全量通过。

未运行图形客户端／真人桌面试玩、PCK／EXE／ZIP 导出、网页构建／部署或对外发布。本轮明确禁止 git 和父目录访问，故未做源码同步或远端读回；该边界优先于早期阶段同步约定。本记录只证明本地修复与定向验证，不代表整体游戏完成或完整阶段验收。
