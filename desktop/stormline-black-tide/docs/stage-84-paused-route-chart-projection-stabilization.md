# Stage 84 / v0.2.50：暂停航线图示投影复用与缓存校验稳定化

mode=stabilization。限定八个文件内完成重构、非法缓存校验与既有入口增测；focused 通过，完整默认门禁待执行。

## 同次投影与缓存边界

Contacts.project_layers(source, world, route_id, size) 只接收原始冻结参数，内部调用一次 Chart.project，再以该次基础图的 center_world、统一 scale_px_per_m 和原 Chart._pixel 转换接触端点。原生 navigation_route_chart_view._reproject 消费这两个结果，保持 projected 信号一次发送且深复制，原绘制次序、文字、比例和北向不变。组合入口不接收外部预计算载荷，无跨调用缓存、计数状态、新资源或额外采样。

Contacts.compose／Contacts.project 的签名及返回契约保留，独立 project 仍执行完整校验。接触校验的 source → empty → identity → 候选不可用 → projection → pixel 优先级保留；基础图始终独立生成，坏接触源仅清空接触层，合法基础图保留。

_valid 对每步 origin／target 复用 Clearance.route_length 的既有有限性／溢出策略，精确核对 distance_m；累计起终距显式要求严格有限数值，保留原步骤号、原 hazard_index、排序、全表源绑定和逐步／平铺副本一致性。实际各10米的两步即使改成9米、11米并同步修正累计字段与接触副本，最终总距仍20米，也整份拒绝；未选末候选或末步骤损坏同样拒绝。

不要求 span_m == end_m-start_m；极小正穿入即使端点舍入重合仍保留原正 span 和 penetrating，不改判相切。合法输入数值、原 schema、几何容差及 Preview／Passages／Clearance 的数值策略均保留。

## 追加测试与兼容性

只在两个既有 Stage83 入口追加函数和各一次调用，无新 suite／重复 runner。14个原纯规则函数与16个原应用函数正文、原断言、容差、顺序及计数方式保留。其余 tests/*.gd／*.cjs、runner 注册和执行逻辑、历史文档逐文件 SHA-256 保留；task-plan 精确保留原前缀，只追加本阶段。

新增独立北向解析夹具：(0,0) → (0,-10) → (0,-20)，礁心(0,-5)／(0,-15)、半径2；每步10米，段内接触[3,7]，累计[3,7]／[13,17]。以标量中心(0,-10)、40米最小范围和64／84像素边距计算统一比例，分别核对接触端点、船位、末点和礁半径；覆盖同形不同ID候选、9+11篡改、零长步骤、极小正span、末候选／末步骤错误类型／NaN／INF、严格序号、重复排序、平铺副本不一致、跨时间／船位／ID／礁源绑定、不可用优先级及输入输出深所有权。

应用增测嵌入原两条真实付费旧格式／显式损管旅程，不复制旅程或入口。检查组合投影基础图保留／接触层清空、配置输入深所有权、projected载荷深所有权、接触输出修改后重投影恢复、连续resize／换候选、同步关闭两源／ID／两层及旧延迟布局回调后的清理／重开。沿用完整只读指纹：Sim、State、Store内存、导航、全部既有观察器、主档／备份和成绩／sidecar字节；原独立Sim与自然终局对照保留。

不新增玩法、屏幕、控件、操作、snapshot、观察器采样、存档写入或玩家档案。Sim／State／Store、经济、维修、工单、航段、上航参考、导航推进及暂停冻结语义不变；三合同快玩、成绩／sidecar、v1格式及旧档可读性保留，旧档不自动启用损管。

## 本轮实际验证

官方 Godot 4.3.stable.official.77dcf97d8，headless／Dummy，既有 focused runner 显式 --log-file 指向 .txt 并隔离用户目录。只执行两个既有Stage83脚本入口；实际命令依次为：

```sh
python -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage83_navigation_route_chart_contacts --suite stage83_navigation_route_chart_contacts_app --evidence-dir "$PWD/tools/runtime/stage84-focused/run1"
python -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -q
python -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage83_navigation_route_chart_contacts --suite stage83_navigation_route_chart_contacts_app --evidence-dir "$PWD/tools/runtime/stage84-focused/final"
```

| 最终同次 focused 入口 | 实测断言／测试 | 失败 | 引擎诊断 |
| --- | ---: | ---: | ---: |
| stage83_navigation_route_chart_contacts | 333 | 0 | 0 |
| stage83_navigation_route_chart_contacts_app | 1353 | 0 | 0 |
| Python tools unittest | 12测试 | 0 | 不启动引擎 |

最终同次两个Godot入口共1686项；两个退出码均0，summary passed=true、full_regression=false、sources_unchanged=true、unexpected_player_files=[]、isolated_profile_score_files=[]，显式引擎日志均存在。新增用例前的run1为170／1285、零失败／诊断，仅作为原入口验证，不与最终数相加。最终summary SHA-256：055b8fed26c136d7b474024c5472ca76e7be05966bb93e491f6969a34fc3e48e。

源码指纹在focused执行前后核对一致，之后仅更新本阶段文档和追加计划。最终交付八个允许文件；改动文本UTF-8 LF、零不可见格式／水印字符。临时指纹、日志、隔离profile、夹具与summary仅在tools/runtime/stage84-focused，读回并记录后清理，不交付缓存或用户档案。

## 未执行门禁

已提供的Stage83发布基线为192872项；这是上游给定基线，本轮未复测其完整结果。遵守本次短会话“最多1–2个定向脚本、禁止worker内完整tools/regression.py”限制，未运行Stage82等额外图示／导航入口、独立headless editor import、完整默认回归或PCK。两个focused入口实际加载相关脚本和应用场景且零诊断，不等于独立editor导入检查。

完整默认回归的本轮总数未知，仍须在单次实际执行中零失败／零引擎诊断且总断言 >=192872，并保留任何更高已验证基线。原测试保留和focused通过不替代该门禁，不拼接focused、历史或重复执行数，不宣称阶段完整通过。

未运行git、访问父目录、镜像／同步或远端操作；无远端commit／文件树／逐文件Git blob读回，不能宣称同步完成。未启动图形客户端或桌面自动化，未真人试玩、生成EXE／ZIP、构建／发布网页或二进制。headless布局及synthetic缓存夹具不等于真人试玩或桌面渲染验收。
