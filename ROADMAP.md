# AWS Platform Roadmap

## 当前状态

- 双栏工作台与 Profile 弹窗修复已完成原生渲染和离线回归，并已安装 arm64 本地构建。此次改动尚未公开发布。
- 已切换为 **0.4.3（28）**通用匿名构建（Universal `arm64` + `x86_64`，macOS 13+），保留 **MIT License** 与 GitHub 公开提交身份：移除依赖 Developer ID 证书签名的 Sparkle 自动更新器及更新清单，设置页提供 GitHub Releases 直达入口；包含 EC2 SSM 交接临时脚本租约与过期残留回收加固，保留规则与边界见 [实施记录](docs/superpowers/plans/2026-10-26-ssm-script-cleanup.md) 与 [发布隐私门禁](docs/release-privacy.md)。
- Universal `AWSPlatform.app`（含 ZIP 与 DMG 盘内应用）采用纯本地 ad-hoc 签名（`Signature=adhoc`、`TeamIdentifier=not set`），外层 DMG 容器本身未签名，已完成打包、结构化匿名断言、26 个第三方依赖许可与深度隐私扫描；Universal 实机启动、Gatekeeper 首次手动放行、Intel／macOS 13 实机及真实 AWS 账号尚未运行验收。
- 用户已确认此前版本既有功能的真实账号日常使用通过；平台、权限、数据量及失败路径的专项覆盖仍需补充，不重新作为整体日常使用验收的阻塞。

## 已实现能力

| 范围 | 当前能力 |
| --- | --- |
| 账号与工作台 | Session 登录、显式 Profile 选择与身份验证、Region 切换、双栏工作台、服务切换菜单、Cmd+K 快速定位及深空蓝／雾银白双主题 |
| 资源浏览 | EC2、Lambda、S3、RDS、ASG、CodeCommit 的列表、详情及已实现子模块 |
| 网络与关联 | 安全组、Route 53、ELBv2、目标组及统一资源关联与精确导航 |
| 监控与费用 | Cost Explorer、CloudWatch 告警／指标／日志、SNS Topic 与配置调用链、Health 当前账号／组织事件 |
| 用户主动操作 | S3 单文件上传／下载和拖拽上传；EC2 Connect 交给外部终端建立 SSM 会话；各服务详情页直达 AWS 控制台 |
| 本地体验 | 收藏、最近访问、中英文界面、深浅色、Lambda 源码预览、日志 JSON 格式化／高亮与权限策略片段复制 |
| 性能与状态隔离 | 服务和详情按需加载、分页、取消、迟到响应隔离及局部失败降级 |
| 更新与分发 | GitHub Releases 版本入口、AWS CLI 版本检查与按安装渠道更新、Universal（`arm64` + `x86_64`）匿名打包 |

所有 AWS 查询绑定当前显式选择且已验证的 Profile；空 Profile 不查询，不自动跨 Profile 聚合。S3 传输和外部 SSM 会话之外，AWS 资源保持只读。具体范围见 [项目规范](AGENTS.md) 和 [使用说明](README.md)。

## 最近验证

- 2026-12-13 01:58  Profile 搜索框通过中英文、深浅色、留白点击聚焦与长错误回归。项目门禁通过，含 1,639 项离线测试。arm64 本机安装后确认搜索框高 38 pt，输入无匹配词可见提示，清空后列表恢复到 300 pt。未选择 Profile 或查询 AWS。
- 2026-12-13 01:34  Profile 弹窗在中英文及深浅色下通过原生布局回归。中文深色测试中，短提示下列表从 214.5 pt 恢复到 300 pt，长错误保留 132 pt 滚动区。项目门禁通过，含 1,639 项离线测试。arm64 构建通过签名与隐私检查，本机确认弹窗间距、无匹配提示与清空搜索恢复。未选择 Profile 或查询 AWS。
- 2026-12-13 00:55  双栏工作台通过 `scripts/verify-before-push.sh`，含构建、1,639 项离线测试、文件规模、差异和设计规范检查。恢复已选 Profile 验证失败时的本地收藏入口后，重新构建并通过 58 项定向回归。以模拟资源检查中英文原生渲染、深浅色、1,000 × 600 pt 主区及 480 pt 窄详情。未使用真实 AWS、建立 SSM 会话或执行实际 S3 传输。
- 2026-11-28 15:43：完成 `DESIGN.md` 同步与 A+B 样式优化并通过 `@verifier` 独立复核；`swift build` 无新增警告、`swift test` 全部 1,635 项测试通过（0 失败，含 `RDSInsightsPresentationTests`、`S3TransferPresentationTests` 与 `ServiceSidebarPresentationTests`），`python3 scripts/harness/verify.py --mode task` 通过（`source-file-lines` 检查 391 个文件、保留 11 个既有超 500 行警告、`ContentView.swift` 为 962 行且新增／修改文件均低于 500 行，`git-diff-check` 与 `design-spec-lint` 均为 0 错误／0 警告）。尚未在真实启动桌面窗口逐页手动截图核对悬停态与各服务卡片视觉渲染。
- 2026-11-25 00:44：完成 AWS 控制台深链跳转、当前 Profile `Cmd+K` 快速定位、日志 JSON 格式化／关键词高亮与错误提示条 IAM 权限动作提取／策略片段复制功能；全量 `swift test -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors` 1,635 项测试全部通过（含新增 7 项 `AWSConsoleURLBuilderTests`、`QuickJumpTests`、`LogAndPermissionEnhancementTests`，0 失败、0 编译警告），`python3 scripts/harness/verify.py --mode task` 通过（`source-file-lines` 检查 389 个文件、保留 11 个既有超 500 行警告、`ContentView.swift` 为 962 行且新增／拆分文件均 <= 250 行，`git-diff-check` 与 `design-spec-lint` 均为 0 错误／0 警告）。尚未运行真实 macOS 桌面窗口（`swift run`、`Cmd+K` 面板交互、点击「在 AWS 控制台打开」调起浏览器与日志界面渲染）验证。
- 2026-11-24 15:13：修复 EC2 Instance ID 及各服务详情页复制按钮缺少点击反馈的问题，新增 `CopyFeedbackState` 与 `ObservedCopyButton` 并统一替换内联 `NSPasteboard` 调用（`EC2DetailHeaderView` 保留 `ViewThatFits` 横纵断点内的已复制状态、切换资源立即复位，支持中英文 `"Copied"` / `"已复制"` 绿色对勾文案、工具提示／辅助功能标签、`accessibilityReduceMotion` 与 1.5 秒自动复位）；全量 `swift test -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors` 1,628 项测试通过（含 6 项新增 `CopyButtonTests` 离线状态机、私有剪贴板、离屏点击与 Vision OCR 检查，0 失败、0 编译警告），`python3 scripts/harness/verify.py --mode task` 通过（`source-file-lines` 377 个文件、11 个既有超 500 行警告，`git-diff-check`、`design-spec-lint` 均为 0 错误／警告）。尚未在真实启动桌面窗口中手动点击复测。
- 2026-11-20 14:22：`anonymous_release_check.py` 改为按 `lipo -archs` 返回的全部架构切片循环校验签名（自动覆盖 `arm64e` 等运行库切片），`build-anonymous-release.sh` 将 `--zip` 归档头与路径校验前置到解包之前，默认要求 Git 工作区干净并在输出目录写入绑定 `source_commit`、`working_tree_clean` 与 DMG／ZIP SHA-256 哈希的 `BUILD_PROVENANCE.json`；65 项脚本测试、文档链接检查及公开发布门禁验证通过。
- 2026-11-20 14:06：修复 Codex 联合复核与重编发现的匿名发布门禁问题：`privacy_scan.py` 改为仅对 Mach-O 纯指令节（`S_ATTR_PURE_INSTRUCTIONS`）与 `LC_CODE_SIGNATURE` 的 `CodeDirectory` 页哈希区收窄短二进制噪声误报（消除带长度前缀记录漏检并保留标识符／证书／权限块完整扫描）、`build-universal.sh` 在 `lipo` 合包前逐架构执行 `strip -S` 避免超过 4 GiB 触发 `FAT_MAGIC_64` 致 `swift-stdlib-tool` 静默跳过运行库并将 `collect-licenses.py` 移至嵌入 `libswift*.dylib` 之后、`anonymous_release_check.py` 增加逐切片签名与许可清单校验和／`PROVENANCE.json`／ZIP 归档头与未签名 DMG 根目录白名单断言、`build-anonymous-release.sh` 拒绝覆盖既有 `--output-dir`；64 项脚本测试、`verify-before-push.sh`（1,622 项 `AWSPlatformTests`）、`audit_readme.py`、公开源码导出与重新构建的 0.4.3（28）Universal 匿名包校验全部通过。
- 2026-11-20 01:44：全量 `swift test -Xswiftc -strict-concurrency=complete -Xswiftc -warnings-as-errors` 1,622 项测试全部通过（0 失败、0 编译器警告），`./scripts/verify-before-push.sh` 全量门禁通过（`source-file-lines` 376 个文件、11 个超 500 行警告，`swift-package-build`、`swift-package-test`、`git-diff-check`、`design-spec-lint` 均 PASS）；包含 Codex 与 Antigravity 联合只读 Review 发现及回归验证。真实 AWS 账号、真实 SSM／SSO 登录、真实 PKG／Homebrew 安装、macOS 13／Intel 实机与真实窗口 Charts `AxisValueLabel` 检查尚未实测。
- 2026-11-19 23:00：双语 README、`AGENTS.md`、`DESIGN.md`、`ROADMAP.md` 及 `docs/`／`scripts/` 核对修正通过 `audit_readme.py` 静态链接检查（0 断链）、`verify-before-push.sh` 全量门禁及 57 项脚本单元测试与隐私导出扫描。
- 2026-11-19 02:10：0.4.3（28）Universal 匿名 Release 构建与校验通过（`build-anonymous-release.sh` 与 `anonymous_release_check.py` 验证 App／ZIP／只读 DMG 均为 `Signature=adhoc` 与 `TeamIdentifier=not set`、含 26 个第三方依赖许可及深度隐私扫描 0 命中）；`verify-before-push.sh` 全量门禁（`AWSPlatformTests` 1,581 项与结构门禁，保留 12 个既有文件规模警告）及 57 项脚本单元测试通过。该结论不包含 Universal 实机启动、Gatekeeper 手动放行、Intel／macOS 13 实机或真实 AWS 验证。
- 2026-10-26 15:05：0.4.2（27）ARM Release 构建、签名、ZIP 完整性及展开归档隐私检查通过；本机安装文件与构建包指纹一致，启动窗口显示新版本且未自动选择 Profile，核对的 2 项偏好字段未变。设置页交互检查因工具自动审批超时未完成；未建立真实 SSM 会话。
- 2026-10-26 11:15：先用假 CLI 复现目录非空导致脚本退出 `1`、未启动会话的问题；修复后 35 项 SSM 定向测试全部通过，覆盖删除权限不足、真实退出码保留、目录／链接保护、启动锁及锁包装进程终止。task 静态门禁通过，保留 12 个既有文件规模警告。本轮未重跑全项目测试，未执行真实 AWS、打包或安装。
- 2026-10-26 00:46：SSM 定向回归 36 项、完整离线测试 1,587 项及 `swift build` 通过；task 静态门禁通过，保留 12 个既有文件规模警告。独立源码复核通过，覆盖有界扫描进度、文件归属／替换保护及锁包装进程终止后的假会话。未建立真实 SSM 会话，未完成 macOS 13 实机验收。
- 2026-10-25 23:26：文档结构、命令代码块、管理标记、差异及 task 静态门禁通过，独立复核确认查询、传输和分发边界保留；完整 Hooks 校验显示四种 Hook 缺失，未安装，未运行产品构建或真实 AWS 验证。

- 2026-10-25 14:21：0.4.2（26）的完整构建、1,566 项应用测试、82 项脚本测试及 release 门禁通过；双架构 App／ZIP／DMG 的一致性、签名、公证、票据、Gatekeeper、隐私与许可检查通过独立复核。五份发布附件匿名下载及两份 HTTPS Feed 的签名、归档绑定和字节一致性通过。该结论不包含新版运行或自动更新安装链。
- 2026-10-25 13:24：0.4.1（25）ARM 临时签名预览的启动、版本、窗口响应及配置／收藏保留通过实际与独立验收；该运行结论不等同于 0.4.2（26）正式版或跨架构运行验收。

## 待验证事项

以下保留专项覆盖范围；自动化测试使用模拟数据，不调用真实 AWS。真实 AWS 查询、S3 写入、SSM 连接及可能产生费用的检查须按对应授权执行。

| 专项 | 未完成的覆盖 |
| --- | --- |
| 新版与平台 | 0.4.3（28）Universal 实机启动、Gatekeeper 首次手动放行与真实账号验证；Intel／macOS 13 实机、真实窗口分栏／键盘／源码滚动及不同资源数据量下的响应 |
| 退出等待与手动升级 | 通过 GitHub Releases 手动覆盖升级后的偏好保留；S3 传输／AWS CLI 更新期间的退出等待、多窗口、跨进程传输及强制退出行为 |
| AWS CLI 更新 | 实际官方 PKG 安装和 Homebrew 升级、管理员授权及失败恢复尚未执行；已有版本检测、模拟和脚本验证不代替真实升级验收 |
| 登录与范围隔离 | SSO 取消／拒绝、登录中切换 Session、共享 Session 的跨账号／角色切换、自定义配置、凭据续期、清空／切换 Profile 后旧数据失效 |
| EC2 与 SSM | CPU Credit 模式及权限降级；分组／EBS 大列表和分页；真实终端交接、CLI／插件／SSO 缓存、SSM 离线及权限失败，应用切换范围后已交接会话的独立管理 |
| S3 浏览与传输 | 大目录首屏／续页／取消重试、特殊 Key、范围切换；实际上传／覆盖并发冲突、下载保护、IAM／KMS、版本控制及 Bucket 实际 Region |
| 各服务数据与权限 | EC2／Lambda／RDS／ASG／CodeCommit 等与控制台的一致性、实际分页和局部权限失败；增强接口失败时基础内容保留 |
| 关联与资源导航 | 安全组、ELBv2、DNS、SNS 的精确目标／跨 Region／全局资源定位及部分失败；收藏和历史的重启恢复、多窗口、删除／无权限／账号变化；配置关系不等于实际流量、网络连通或 DNS 传播 |
| 指标、日志与费用 | 相同 UTC 时段／聚合／币种的控制台对照，空值／估算／退款、函数日志隔离、实际分页／取消／显示上限及收费提示；Cost 的账号范围与资源 Region 独立性 |
| Health 与组织 | Support 计划及 IAM 限制、组织启用与管理／委派管理员视角、受影响账号／资源、90 天范围、分页和模式切换；不自动启用组织服务 |

专项记录进一步包含 SNS Endpoint 遮罩、Topic／告警类型与动作关系、全局收藏不改变资源 Region 等服务边界。详细实施与验收记录通过下方入口查阅；未逐项覆盖的场景继续保持待验证。

## 工程待办

- 两项 RDS 窄窗原生测试通过，但 `RDSInsightsPresentationTests.swift` 在窗口展示时重复报告负宽度警告，需定位几何计算并核对实际窗口。
- 将同步配置读取移离主线程，并提供加载／取消状态，避免首次权限授权期间窗口等待；云占位保护当前仅为元数据预检，路径中间目录及元数据变化边界仍需评估，不保证所有文件系统 I/O 均不等待。
- Swift Charts 的 `AxisValueLabel anchor` 警告待定位；离线图表可读不代表根因已修复，需结合真实窗口及 macOS 13 验证。
- 补充 S3 Bucket 详情的细粒度 AWS 错误模拟测试，并测量大目录分页首屏等待和多次追加后的内存占用。
- 接入视觉硬编码 baseline／增量扫描及全部支持主题的自动验收；设计结构 lint 不替代完整设计治理。
- 共享检测器尚无适用的 SwiftPM macOS Profile／Adapter，继续使用已确认的原生构建／测试入口；不声明 XcodeGen 能力。

## 未排期候选

以下均为候选，实施前需确认范围、依赖和顺序；查询继续遵循当前 Profile 的作用域。

- **监控**：Lambda X-Ray Trace；评估 EC2 实例与 ASG 归属关联展示的现有覆盖和后续范围。ASG 基础查询、成员、策略、活动及模板／刷新记录已实现。
- **权限诊断**：错误提示条现已支持从访问拒绝详情中提取显式缺失的 `service:Action` 并一键复制最小 IAM Policy JSON 片段；逐接口调用结果与完整缺少读取权限矩阵仍在未排期候选范围。
- **资源关系**：按需查询 S3 Bucket 通知与 Lambda 异步目标，评估请求开销、区域和部分失败；配置无法完整发现代码内 Publish。
- **资源跳转**：全部 15 个服务与 S3 前缀／对象的 AWS 控制台深链、当前 Profile `Cmd+K` 快速定位，以及 DNS Region 查询／关联跳转／全局记录定位已实现；其他关系的同 Profile 显式跨 Region 跳转仍待评估。
- **S3 内容预览**：文本／JSON／图片预览，先确定大小、类型、费用和敏感内容展示边界。
- **跨 Region 搜索**：在当前 Profile 下查询用户选定的多个 Region，明确并发、取消、局部权限和调用开销。
- **配置快照**：按 Profile／资源身份隔离的配置保存与比较，不创建 EBS Snapshot 或写入其他 AWS 资源。
- **Cost 扩展**：月末费用预测与区间、只读查看已有预算和费用异常，历史不足时提示预测不可用；创建预算、订阅及通知不在当前范围内。
- **资源级费用**：评估服务覆盖、启用条件、时间窗口和分摊口径，不预先承诺每个资源均有完整精确成本。

## 最近完成

- 2026-12-13 01:58  Profile 搜索框加高至 38 pt，采用工作台搜索图标、圆角及焦点描边，点击输入框内的留白也可聚焦。
- 2026-12-13 01:34  修复 Profile 弹窗在短提示下挤压搜索框和列表的问题，状态区按内容取高，长错误仍可滚动。
- 2026-12-13 00:55  主窗口整合快速跳转、身份、区域和主题切换，服务与工作区入口移入列表上方菜单。EC2 更新状态与收藏筛选、详情快捷操作、四项摘要和安全规则优先布局，跳转时清除冲突筛选。同步双语说明与原生截图。
- 2026-11-28 15:43：完成 `DESIGN.md` 同步与桌面端 A+B 样式优化：在 `WorkspaceLayout` 登记悬停（`0.05`）、选中（`0.18`）与非 EC2 卡片表面 token 并为侧栏服务行和 EC2 快速筛选补齐 `onHover`；新增共享 `.surfaceCard()`（8 pt 圆角与 1 px 轻描边／高对比度适配）收敛全仓 24 处重复卡片表面（保留 EC2 摘要与 SNS 节点专属规则）；将 `NoticeBanner` 正文提至 `.callout`，收拢 `ResourceRelationshipsView` 重复导航提示至按钮 `.help`；将 18 个资源列表次行从 `.caption` 提至语义 `.subheadline`，并抽出轻量共享 `ResourceDetailHeader` 统一非 EC2 服务详情顶栏层级与留白。
- 2026-11-25 00:44：补齐现有功能的三项运维工作流增强：一是在全部 15 个已接入服务（含 EC2、CloudWatch 日志组及 S3 Bucket／前缀／对象）新增按 `aws`／`aws-cn`／`aws-us-gov` 分区构建且零额外 API 调用的「在 AWS 控制台打开」深链入口；二是新增全局 `Cmd+K` 快速跳转面板与侧栏入口，仅基于当前已验证 Profile 的已加载资源、同作用域收藏与最近访问、服务／工作区，以及 AWS 资源 ID／IPv4／ARN 推断跳转，严格遵循零后台隐式查询与多 Profile 作用域校验；三是为 CloudWatch 日志与 Lambda 日志接入共用的 `LogEventCardView`（有界 128 KiB JSON 格式化切换与本地／FilterPattern 关键词高亮），并在 `PermissionDiagnostic`／`UserFacingError`／`NoticeBanner` 中实现剥离 ARN 与账号信息的显式 `service:Action` 提取及一键复制最小 IAM Policy JSON 片段。
- 2026-11-20 14:06：落实 Codex 复核反馈并完成基于最新 `main` 的 0.4.3（28）匿名通用发布包重构：收窄 `privacy_scan.py` 至 Mach-O 纯指令节与 `CodeDirectory` 页哈希区、修复 `build-universal.sh` 合包前分片 `strip -S` 与运行库许可采集顺序、改为拒绝覆盖既有 `--output-dir` 并原子移入已校验产物、补齐 `anonymous_release_check.py` 逐切片签名与许可哈希／ZIP 归档头／未签名 DMG 核验并统一双语文档口径。
- 2026-11-20 01:44：联合完成全部三批功能／安全修复、第 2 阶段 UI 交互优化与最终联合 Review 收口。第 1–3 批补齐服务端稳定主体与身份代次绑定、SSM 终端交接主体校验与配置异步加载、S3 下载原子提交与继承 ACL 防护、S3 桶详情加载拆分、Auto Scaling 默认启动模板版本解析、共享格式化锁、Fake-Process CLI 测试，以及统一重置解绑／导航校验；UI 阶段完成 `AWSService.displayTitle(locale:)` 本地化补齐、S3 详情加载／重试入口、S3 对象行与原生 `List` 选区协作、EC2 状态色／快速筛选／复制提示组件复用、`LambdaDetailView` 视图拆分（317／392 行）、Profile 键盘列表滚动高亮、费用正占比说明，以及配置重读使当前 Profile 失效时的收藏跳转错误提示保留。
- 2026-11-19 23:00：核对并修正双语 README、`AGENTS.md`、`DESIGN.md` 与中文辅助文档：`README.md`／`README.zh-CN.md` 同步删除 `app-update restart`／`应用更新重启`、统一 SNS `View relationships`／「查看关联」按钮名、更新模块级结构树、补齐中文 EC2 的 Auto Scaling 说明与双语工程规范入口、补充 `AGENTS.md` 核心目录及 Swift 6.2+ 工具链指针，并修复 `# AWS Platform 设计系统` 及中文链接后缀空格排版。
- 2026-11-19 02:10：完成 0.4.3（28）匿名通用分发与开源准备：移除 Sparkle 自动更新器及签名更新清单、设置页改用 GitHub Releases 链接、新增 Universal 匿名打包与结构校验脚本（`anonymous_release_check.py`／`build-anonymous-release.sh`），并修复 `privacy_scan.py` 的跨分块边界汇编归属误报与短二进制噪声误报。
- 2026-10-26 15:05：将 SSM 简化修复打包安装为本机 0.4.2（27）ARM 临时签名预览，保留旧应用供回退；未推送、发布或修改更新清单。
- 2026-10-26 11:15：简化 SSM 交接清理：专属私有父目录替代全局临时目录游标，移除文件隔离／恢复及对应测试钩子；清理器由 297 行减至 212 行。清理不完整在终端显示双语警告与残留目录，保持会话退出码；目录归属、标记、符号链接、硬链接和活动锁保护保留。旧布局保守保留；仅完成源码阶段。
- 2026-10-26 00:46：修复 SSM 成功移交但未执行时的脚本残留：新增带版本标记的私有租约、满 24 小时的有界后台回收及跨批次扫描进度；执行前移除定位文件，保留活动启动、未知内容及无标记旧目录。新增 21 项回归测试，双语 README 同步；仅完成源码阶段。
- 2026-10-25 23:26：`AGENTS.md` 补充产品定位与执行手册说明，英文正文改为中文，测试指南改为复用已定义目标；保留 Profile、S3、SSM 和更新分发规则。

- 2026-10-25 14:42：按全局隐私规则收敛进度文档，保留验收边界、工程缺口及未排期候选，移除本机操作流水和重复历史。
- 2026-10-25 14:21：发布 0.4.2（26）双架构正式包及签名更新清单，发布记录、下载入口和清单保持一致。

## 参考入口

- [功能与使用说明](README.md)
- [0.4.2 发布与验收记录](docs/superpowers/plans/2026-10-25-release-0.4.2.md)
- [发布隐私门禁](docs/release-privacy.md)
- [查询费用与按需加载边界](docs/aws-query-costs.md)
- [服务子模块实施记录](docs/superpowers/plans/2026-10-18-service-submodules.md)
- [审查修复记录](docs/superpowers/plans/2026-10-24-audit-remediation.md)
- [CLI 与配置保护记录](docs/superpowers/plans/2026-10-24-aws-cli-update.md)

以上结论按各条记录的验证范围适用；源码、离线测试、正式发布和真实运行验收分别记录。
