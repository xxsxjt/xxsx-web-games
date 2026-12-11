# 阶段 80 / v0.2.46：导航礁圈几何核与暂停呈现稳定化

本阶段为 **stabilization**。本地实现及两个定向入口已通过；完整注册回归和总断言门禁尚未实测，不能据此声称阶段完整验收。

## 实际修改

- `navigation_clearance.gd` 提供唯一的严格有限 Vector2／int 或 float／非空 String 校验，供 clearance、route preview、reef passages 使用；inspection 的时钟也复用数值校验。保持 bool／字符串数字拒绝、缺省 hazard 字段、非 reef 过滤和原校验调用位置。
- 将 Stage78 生成与 Stage79 整份验证重复的路线长度计算合并为同一 `route_length`。保留原生 offset／原生 length 溢出拒绝、标量平方根、零长步骤及次正规 Vector2 长度。内部 NaN 仅作拒绝哨兵，不进入公开结果。Clearance 原来允许更长有限标量线段的边界独立保留，不扩大路线可用范围。
- 修复可复现的共线极小半径问题：原先正但已丢失精度的次正规 `radius * radius` 会产生错误半弦长；分解平方根本身也可能舍入一位。垂距严格为零时，半弦长直接取半径这一解析值；其他情形保留原乘积及分解回退，无 epsilon 或分类宽容差。
- HUD 在同一 eligibility 结果下对三份导航仪表载荷统一检查 Dictionary 并深复制，不可查看时全部清空；错误可选容器显示原不可用文案。关闭时递增现有绘制序号，使旧 deferred 工作失效；恢复焦点前检查现有 scroll 有效性。未新增控件、操作或状态字段；原唯一 ScrollContainer、wrapping Label、延迟布局和滚动夹紧保留。
- 版本字段按既有格式更新为 `0.2.46`，README 仅更新当前阶段说明。

公开 schema、字段顺序、验证优先级、严格最小值及排序 tie、available／reason／state／text、深复制所有权均保留；数值修复只影响共线弦长精度。Main 同次快照捕获路径未改；Stage78 距离预览独立保留。未修改模拟、经济、Damage、Catalog、Records、Review、State、Store、v1、sidecar、三快玩合同、成绩或持久化格式；未新增玩法、屏幕、快捷键、估计或导航动作。

## 测试组织与覆盖

遵守短会话仅运行两个 Godot 脚本的限制，直接在现有、已注册的 Stage79 纯规则和应用入口追加 focused 函数。没有新增 suite，没有重复执行历史套件来增加计数；`tools/regression.py` 全部字节保持原样。所有原测试函数及原断言保留；其他既有测试和历史阶段文档字节未变，task-plan 只在末尾追加。

纯规则新增 **871** 项，涵盖共享校验、路线长度策略、零长／次正规值／原生溢出、有限段外最近点、零半径／端点相切／穿透、极小及超大半径、独立解析区间、反向与四次正交旋转／平移、精确字段顺序及重复投影字节、混合 hazard、重名／同礁多段、排序 tie、断裂末步骤与末 hazard 同时错误时的拒绝优先级、整份拒绝、Stage78 独立性及输入／输出所有权。原 Stage79 全部解析、严格拒绝、精度和深所有权测试继续执行。

应用新增 **233** 项：focused 函数 **159**，既有清理 helper 在全部原调用点增加两份旧载荷的清理断言 **74**。复用真实 MainScene／State／Store、原付费合同和旧／损管远征，原等价 Sim 逐步、自然失败结算、档案及 sidecar 字节、观察器及所有生命周期测试完整执行。追加错误可选容器、eligibility 四种守卫、无等待连续 present／close／reopen，以及 960×360、1280×360、960×480、960×600 的长 Unicode／markup-like／多行文本替换和收缩，检查唯一滚动、实际滚动面积、原动作、末行到达与夹紧。短窗口高度可小于整段 Label，按末行边界检查可达性。恢复驾驶、失焦、持键抑制、终局、返坞、重读、替换远征和三快玩切换同时加强清理检查。异常输入和布局夹具是 synthetic，不视作真实驾驶或真人渲染。

## 命令与结果

仅使用 Godot 4.3 official headless／Dummy，显式 `.txt` engine 日志与隔离 profile；最终命令为：

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage79_navigation_reef_passages --suite stage79_navigation_reef_passages_app --evidence-dir "$PWD/tools/runtime/stage80-geometry/accepted"
python3 -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -q
```

| 最终入口 | 断言／测试 | 失败 | 引擎诊断 | 退出码 |
| --- | ---: | ---: | ---: | ---: |
| stage79_navigation_reef_passages（含 Stage80） | 2945 | 0 | 0 | 0 |
| stage79_navigation_reef_passages_app（含 Stage80） | 5672 | 0 | 0 | 0 |
| Python tools unittest | 12 测试 | 0 | 不启动引擎 | 0 |

最终同一次 Godot 定向执行 **8617 项断言／0 失败／0 引擎诊断**，较原两入口 7513 项净增 **1104**。Python 测试数不并入 Godot 断言。summary 读回 `passed=true`、`full_regression=false`、`sources_unchanged=true`、`unexpected_player_files=[]`。源码清单摘要和保留核验见下方追加回执；临时 runtime／profile／日志在读回后清理，不交付产物。

开发过程中实际重跑记录如下；仅运行同样两个入口，不把重跑相加作为最终断言数，也未放宽新增的精确断言：

| 运行目录后缀 | 纯规则断言／失败／去重诊断 | 应用断言／失败／诊断 |
| --- | --- | --- |
| final | 2945／1／1 | 5672／0／0 |
| verified | 2943／2／2 | 5672／0／0 |
| rechecked | 2945／1／1 | 5672／0／0 |
| precision | 2945／1／1 | 未重跑 |
| accepted | 2945／0／0 | 5672／0／0 |

首轮新增精确微小弦长断言发现次正规乘积精度问题；中间回退实验仍有舍入和不可用结果，最后采用共线解析半弦长修复。失败轮诊断均为 FAIL 行，无 SCRIPT ERROR／ERROR／WARNING；最终两入口全部零失败、零诊断。

## 未执行门禁

**最终全量 QA 断言数未测。>=178247 及任何更高现有基线仍为强制门槛；本轮不能声称已实测达到。** 原测试和执行选择逻辑未删改，新增断言只追加；8617 是定向计数，不能与历史计数拼接冒充全量。遵守短会话限制未运行完整默认回归，也未单独运行 Stage71–74、Stage78 及其他导航／暂停脚本；Stage79 两入口包含其真实组合依赖和原暂停生命周期，但不代替这些独立入口的回归证据。独立 editor import 亦未执行；本轮脚本加载和真实场景依赖解析无引擎诊断。

未执行图形客户端、桌面自动化、真人试玩、导出、可执行包、网页构建或发布；不称游戏整体完成。

最终源码清单 SHA-256（路径排序、每行 `path sha256\n`）：`27fbfbf5235525f19a18bea790e5b473a8e95e69414fb0804c0888f929eda877`。保留核验确认：除两个追加测试入口和 task-plan 末尾之外，其余既有 tests／docs 字节未变；回归 runner 全字节未变。
