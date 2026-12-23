# Android：构建、试装与发布

## 工具链

Flutter 3.47.5、Gradle 8.14.3、AGP 8.11.1、Kotlin 2.2.20、Java 17，compileSdk 36。

- Windows 开发机：Flutter 在 `C:\src\flutter\bin`；Android SDK 与 JDK 在 `C:\Users\hhikr\dev`（`android-sdk`、`jdk-17`，用
  `flutter config --android-sdk/--jdk-dir` 指定，没有写环境变量；`install_local.ps1` 在缺 `ANDROID_HOME`/`JAVA_HOME` 时自动指向这里）。
- Linux：`/home/hhikr/flutter/bin`；可用 `tools/setup.sh`（交互向导，构建/安装，可起本地 HTTP 服务提供知识库）。
- 云端会话没有 Android SDK（见 `CLOUD_DEV.md`）。
- Flutter 迁移器会往 `android/gradle.properties` 加 `android.builtInKotlin/newDsl=false`；提交前 `git checkout -- android/gradle.properties`。
- 改了 `android/` 下的 Kotlin/清单后，`flutter build apk --debug` 本机编译检查（debug 包不能发布）。

## 本机试装（不经 GitHub）

手机开 USB 调试并连上电脑：

```powershell
.\tools\install_local.ps1 -Build -Kb     # 构建 release APK（release key 签名、烘入 tools/release_gamedata.env 的 URL/SHA）、安装、拷知识库
.\tools\install_local.ps1 -BuildOnly     # 只构建（同上的签名与 URL/SHA），不需要连手机；直接 flutter build apk 的包没有知识库地址，下载会报“未配置 GameData release asset URL”
.\tools\install_local.ps1                # 只安装最新的本地 APK
.\tools\install_local.ps1 -Kb -KbOnly    # 只拷知识库
.\tools\install_local.ps1 -DryRun
```

知识库默认是 `build\gamedata_rebuild\arklores_gamedata_zh.db.gz`（2026-10-19 本机重建的那份；服务器 2026-11-02 起自动更新，`gamedata-channel` 上的官方库比它新；`-KbFile <gz>` 指定别的；终末地固定是 `build\endfield\arklores_endfield_zh.db.gz`），
被拷成应用目录里的 `arklores_gamedata_zh.db.download.gz`；打开 设置 → 知识库，
点“下载”即离线校验 SHA 并安装。**APK 必须是用这个 gz 的 SHA 构建的**（改了知识库就先改 `release_gamedata.env` 再 `-Build`；库所基于的上游提交变了，`GAMEDATA_DB_COMMIT` / `GAMEDATA_DB_COMMIT_DATE` 也要改，见 `GAMEDATA_BUILD_PIPELINE.md` §7）。

签名：`tools/arklores-release.jks` + `tools/android_signing.properties`（gitignored，绝不提交、绝不打印）。没有它们时本地
`flutter build apk --release` 会退回 debug key，这样的包不能覆盖安装正式版、也不能发布。

## App 内更新（0.20）

设置 → 帮助与引导，页面上直接有更新：显示当前版本和 build，可手动检查、下载并安装新版本。“新版本更新提示”默认开启，启动或回到前台时每 24 小时最多检查一次（失败的检查也计入间隔）；发现新版本时在 App 内弹窗提示（展示 Release 说明首段，提供“新版本时不提示更新”“稍后”“去更新”），不会自动下载。设置页里展示的更新简介同样仅截取 Release 说明首段。

版本来自 `hhikr/ArkLores` 的公开 GitHub Releases API（不带 token，附带 `Cache-Control: no-cache` 防缓存头与瞬时 5xx/网络重试；若触发 403/429 匿名限流，自动降级读取 `github.com/hhikr/ArkLores/releases/latest` 并校验 `.sha256`）。只接受非草稿、非预发布且 tag 为 `v主版本.次版本.修订号` 的 App Release，跳过 `gamedata-channel`；同时比较三段版本号与 build 号（优先读 `<!-- arklores-build: N -->`，回退正文 `build N`），无 build 标记的同版本重打包则按已安装记录的 `.sha256` 辅助识别。安装包与校验文件须分别命名为 `ArkLores-<版本>.apk` 和 `ArkLores-<版本>.apk.sha256`，与发布脚本一致。

下载复用断点续传和 `BackgroundWork`，离开更新页后继续。文件放在应用缓存 `updates/`，SHA-256 不符就删除，不交给安装器。Android 通过 `arklores/app_update` MethodChannel 调用系统安装器；FileProvider 只共享该缓存目录的成品 APK。未允许“安装未知应用”时，页面说明原因并提供系统设置入口；允许后返回更新页继续安装。

发布 APK 由 CI 签名，只有签名一致且 build 更高的包才能覆盖更新。CI 签名的正式包之间可以更新；本机 debug key 签名的包不能被 CI 包覆盖。使用同一正式签名构建的本地包不受此限制。App 比较 Release 的语义版本，最终由 Android 校验签名和 build。

原生通道已随 0.20.0、0.21.0 的发布 APK 编译。真机仍需验证（没有记录）：未知来源权限的拒绝与允许、从设置返回、取消安装后的重试、切到后台下载与断点续传，以及两个 CI 签名包之间的覆盖安装。

## 真机问答调试（0.14，`tools/phone_ask.dart`）

在电脑上向手机里的 App 提问，App 把界面上显示的内容实时传回终端：工作过程每一步（工具与参数、找到了什么、失败原因、子助手）、
思考、状态行（等待服务商等）、答案文字（替换/重写也标出来）、最后的状态与用量。不是界面的逐像素还原，是大致的文字。

```powershell
.\tools\install_local.ps1 -Build -Bridge      # 带桥构建并安装（只用于本机测试，发布的包里没有桥）
dart run tools/phone_ask.dart "问题"           # 提问并等答案
dart run tools/phone_ask.dart -i "问题"        # 答完后在终端里接着追问
dart run tools/phone_ask.dart                  # 只看：手机上手动提的问题也实时显示
dart run tools/phone_ask.dart --new --wiki=off --full "问题"   # 新对话、关 Wiki、打印工具的完整输出
dart run tools/phone_ask.dart --kb=status                    # 知识库页的按钮：status / install / check / update
dart run tools/phone_ask.dart --kb=install --game=endfield   # 装官方库（应用目录里有 *.download.gz 时离线装）
dart run tools/phone_ask.dart --kb=update                    # 明日方舟“用游戏数据更新”，逐阶段打印进度与更新报告
```

- 原理：`--dart-define=ARKLORES_PHONE_BRIDGE=true` 的 App 每 3 秒尝试连接手机上的 `ws://127.0.0.1:47321`；`phone_ask.dart` 运行
  `adb reverse tcp:47321 tcp:47321` 并在电脑上监听，所以连接只经 USB 到达这台电脑，手机上不开端口。代码在 `lib/features/ai/phone_bridge.dart`。
- 问题像在输入框里输入一样提出（App 切到问答页），之后的追问沿用同一对话；`--wiki/--delegate/--think=on|off` 改的是 App 里的回答选项（会保存）。
  问题写成 `/review` 或 `/digest` 时不提问，而是按最后一条答案下方的“复核”/“提要”按钮（0.14）。
- 终端显示同时写入 `build/phone_sessions/<时间>.log`（文字）与 `.jsonl`（事件）；App 开着“保存 AI 对话记录”时，每题答完把会话文件
  （`conversation_<id>.json`）从手机拉到同一目录。
- Ctrl+C 一次取消当前问题，两次退出。App 被切到后台时系统可能暂停连接，回到前台会自动重连（问答本身在前台服务里继续）。
- 没有手机时 `--no-adb` 连本机运行的 App（例如 `flutter run -d windows --dart-define=ARKLORES_PHONE_BRIDGE=true`）。

### 把本机构建的知识库装到手机上

App 只认校验值与构建时写进去的一致的库，所以要连包一起装：

1. 把两个 `.gz` 的 SHA-256 临时写进 `tools/release_gamedata.env`（库所基于的上游提交不是文件里那个时，`GAMEDATA_DB_COMMIT` / `GAMEDATA_DB_COMMIT_DATE` 也临时改掉：
   App 按它判断要不要提示替换本机更新过的库），然后 `install_local.ps1 -Build -Bridge -Kb -Ef`
   （`-Kb` / `-Ef` 把两个 gz 推到应用目录，文件名 `arklores_gamedata_zh.db.download.gz`、`arklores_endfield_zh.db.download.gz`）。
   **构建完立刻还原这个文件**（`git checkout -- tools/release_gamedata.env`，不提交）。
2. 安装：`dart run tools/phone_ask.dart --kb=install`（终末地加 `--game=endfield`）——等于在知识库页按“下载 / 更新 / 重新下载 / 换回官方版本”，
   应用目录里有那个 gz 时离线校验安装，最后一行打印装上的库的大小、行数和上游提交。也可以让开发者在页面上点；
   由人来点时要等推送**完成后**再点：推送中途点了，App 会去下载旧资产、校验不过、把文件删掉，要重推。
3. 装好后 gz 会被用掉；要再装一次得重新推（`install_local.ps1 -KbOnly -Kb`）。

### 桥能做什么、看到什么

- 知识库页的按钮：`phone_ask.dart` 的 `--kb=` 取 `status`、`install`、`check`、`update`（可加 `--game=endfield`、`--allow-full`）。`check` / `update` 是明日方舟页的
  “检查更新”“拉取并更新”，逐阶段打印进度，结束时打印更新报告和库的状态。**`update` 会改手机上的库，跑之前先问开发者。**
- 桥拿到的是 App 的状态，不是屏幕：步骤的种类、顺序、参数，思考文字，状态行，答案的文字和出处，用量，知识库命令的阶段和报告可以信终端；
  出处卡、答案的排版与折叠、思考面板、滚动行为、知识库页上按钮的可用状态和文案要看屏幕（`adb shell screencap`，App 在前台、手机亮着时）。
- 手机上的验证由开发者自己做：把包和库装好、说明要看哪里即可。不要替开发者解锁手机，不要用 adb 去点，不要为了“看一眼”在手机上跑更新。

## 发布（开发者明确同意后）

1. 改 `pubspec.yaml` 版本（Android build 号递增，v1.2.0 是 51）与 `lib/shared/app_version.dart`，更新 CHANGELOG 与文档。
2. 先 `git fetch`，确认 `origin/main` 没有这条分支之外的新提交（别的会话可能已经发过版），有就先合进来再跑测试。
3. 知识库有变化：按 `GAMEDATA_BUILD_PIPELINE.md` §7 先发布知识库（`tools/publish_gamedata.ps1`，原地替换 `gamedata-channel` Release 上的文件）。
   知识库只放在那里，App 的 Release 不带知识库。
4. 工作区干净（`coverage/` 已 gitignore），提交并推送功能分支。
5. `.\tools\release_app.ps1 -Version <v> -NotesFile <说明.md> [-Stable] [-Ci]`（Linux/云端：`tools/release_app.sh`，`STABLE=1`）：
   默认在本机调用 `install_local.ps1 -BuildOnly` 构建并用正式密钥签名（约 2 分钟），推 `release/v<v>`、建 Release 并上传 APK 和 `.sha256`；传入 `-Ci` 时改由 GitHub Actions `android-release.yml` 构建签名并校验证书指纹 `b1b09ebf…e364` 后下载上传。
   说明的格式：第一段一句话说这一版是什么；接着按方面分节；末尾 `---` 后一行“知识库：统一放在 [知识库（App 从这里检查更新）](…/releases/tag/gamedata-channel)……”，再一行 APK 的 SHA-256。
6. 开 PR 把功能分支合回 `main`（开发者合并）；合并后删掉功能分支；撤下被正式版取代的预发布（Release 与 tag）；删掉 `release/v<v>` 分支（tag 指向同一提交）。

建 Release 的请求失败（v0.11.0 遇到 GitHub 500）时：APK 已在 `%TEMP%\arklores_release_<v>`，用 REST 补建 Release 并上传，不要重推 release 分支
（重推会重新构建，APK 哈希会变）。

版本号被预发布用过时（如 v0.21.0）：先删掉旧的 tag 和 `release/v<v>` 分支再发。tag 还在的话，GitHub 会把新 Release 挂到旧提交上，脚本也会因为 release 分支已存在而停下。

## 常见问题

- 找不到设备：`adb devices` 状态要是 `device`；`unauthorized` 时在手机上确认授权。
- 调 `install_local.ps1` 时不要加 `2>&1`：PowerShell 5.1 会把 adb 写到 stderr 的进度当成错误，脚本中途停下（安装其实成功）。
- 本机构建的知识库（SHA 与 `release_gamedata.env` 不同）要连包一起装，见上面“把本机构建的知识库装到手机上”。
- 知识库下载卡住：用 Release 页面手动下载 gz，改名为 `arklores_gamedata_zh.db.download.gz` 放进应用目录，再点“下载”。
- 磁盘：C 盘满时 `flutter test` 编译失败后会卡住很久；全量测试（`flutter test --concurrency=2 --exclude-tags live`）正常约 2 分钟，明显变慢先查剩余空间。
