# 吉利随行 Geely Relay

**手机上查看爱车状态、远程控车，也能回看行程。**

吉利随行是面向车主的非官方 Flutter 客户端。App 直接连接吉利服务，无需自建后端。

**当前版本 1.1.30+55** · Android 已完成构建和安装验证，iOS 真机验证待完成。

[快速开始](#快速开始) · [更新记录](CHANGELOG.md) · [使用说明与验证边界](docs/implementation.md)

## 界面预览

<p align="center">
  <a href="docs/screenshots/vehicle-home.png"><img src="docs/screenshots/vehicle-home.png" width="220" alt="爱车首页，显示续航、油耗、里程和快捷车控"></a>
  <a href="docs/screenshots/notification-center.png"><img src="docs/screenshots/notification-center.png" width="207" alt="通知中心，按日期显示车控结果和车辆消息"></a>
  <a href="docs/screenshots/login.png"><img src="docs/screenshots/login.png" width="220" alt="登录页，提供手机号和短信验证码输入"></a>
</p>

<p align="center">
  <a href="docs/screenshots/vehicle-health.png"><img src="docs/screenshots/vehicle-health.png" width="220" alt="车辆健康页，显示底盘示意和胎压"></a>
  <a href="docs/screenshots/windows.png"><img src="docs/screenshots/windows.png" width="220" alt="门窗控制页，显示车辆模型和车窗操作"></a>
  <a href="docs/screenshots/climate.png"><img src="docs/screenshots/climate.png" width="220" alt="空调控制页，显示座舱预览和温度控制"></a>
</p>

截图取自各版本的界面测试，使用示例数据。点击截图可查看原图。

## 功能亮点

- **爱车状态一目了然**。查看续航、油耗、里程、位置和天气，展开首页即可进入胎压等健康详情及常用车控。
- **远程车控有结果**。控制车锁、车窗、空调和座椅，或发起寻车。请求下发后可继续使用 App，车辆响应后会显示结果。滑动操作车锁后仍需确认。
- **在通知中心回看车辆消息**。车控结果、车辆提醒与官方消息集中展示，支持分类、按日期浏览、查看详情和全部标为已读。
- **回看路线与用车花费**。使用高德地图、路况、行车日志、轨迹和速度曲线回顾旅程。用加油提醒和费用账本记录实测油耗及百公里油费。
- **按习惯设置爱车**。支持车辆分享、本机围栏、保养提醒和脱敏诊断日志导出。可跟随系统切换浅深色，各页面使用同一份已保存车漆。

支持短信验证码登录、Android 原生极验验证和会话续期，登录数据保存在系统安全存储中。

## 快速开始

需要 Flutter stable、Dart SDK >= 3.10、Android SDK 与 JDK 21。iOS 构建另需 macOS、Xcode 及签名配置。

```sh
python3 tool/setup_local_config.py
flutter pub get
```

填写本地配置：

| 文件 | 用途 |
| --- | --- |
| `assets/connection.json` | 自己有权使用的接口头、签名材料与车辆标识加密配置 |
| `assets/maps/config.json` | 高德 JS API Key、安全码及 Web 服务 Key |

初始化脚本不会覆盖已有配置。模板仅提供结构，不含可用密钥。真实配置、验证码、登录令牌、账号数据、签名证书和安装包不提交到 Git。

```sh
flutter run -d <device-id>
flutter build apk --release --target-platform android-arm64
adb -s <device-id> install -r build/app/outputs/flutter-apk/app-release.apk
```

更新手机上的应用使用 `adb install -r` 保留现有数据；不要先卸载。

## 检查与测试

```sh
flutter analyze
flutter test
python3 tool/check_release_captcha_resources.py build/app/outputs/flutter-apk/app-release.apk
node tool/check_map_track.js
node tool/check_map_behavior.mjs
```

1.1.30 最近一次检查：154 项 Flutter 测试通过、1 项原有测试跳过，静态分析、正式 APK 构建及验证码资源检查通过。前端工程与 UI 工程分别完成独立 AI 审查，布局截图包含浅深色、320px 窄屏及 1.35 字号；截图来自测试数据渲染，不代表所有功能均已真车验证。

`REVIEW_SHOTS=true` 的截图测试依赖本地字体环境。普通测试使用隔离数据，不操作真实车辆。

真实车控测试会开锁、开合车窗或启动空调，须由车主明确授权并确认车辆安全。测试入口默认关闭，具体流程见[车控验证记录](docs/control-callback-1.1.28.md)。集成测试工具默认可能卸载应用；日常手机不要直接运行默认 `flutter drive`。专用脚本要求显式启用真实车控，固定使用 `--keep-app-running`，退出时覆盖安装预先构建的正常 APK。

## 数据与已知限制

- 官方数据缺失时显示未知，不补造位置、读数、轨迹或执行结果。“已下发”仅表示请求受理，不等于车辆执行成功；每次操作只提交一次，网络恢复仅重试结果查询。
- 当前结果通知在 App 内显示，没有新增系统推送服务。进程被系统终止后，不保证继续等待或恢复未完成的车控任务。
- 车控受车型能力、权限及车辆条件影响。实车复测仍有启动类操作被车辆以 2048 拒绝，要求本地启动车辆；这类结果记为失败。座椅和座舱通风的能力门禁尚未按所有单项能力细分。
- 行程页合计是已加载行程之和，不是车辆总里程。已收到“加载更多后仅到 11 月 25 日、历史不完整”的反馈，原因尚未确认；不保证已取回完整历史，也没有证据认定更早记录已被删除。
- 加油检测仅在同步有效新车况时比较同车油量，增加至少 5 个百分点后提示录入；App 关闭后不持续监测。实测油耗按两次加满之间的升数和里程计算，未闭合区间显示未知。
- 账本、已读状态、围栏等本机数据按账号和车辆隔离；退出登录会清除本机数据，需保留的记录请先导出。通知已读保存在本机，不与官方 App 同步。
- 展示预览不会发送控制请求。iOS 真机与原生验证码能力尚未完成验证。

## 文档与代码

- [更新记录](CHANGELOG.md)
- [实现结构与验证边界](docs/implementation.md)
- [异步车控修复与实车验证](docs/control-callback-1.1.28.md)
- [脱敏实车结果](docs/control-callback-results-1.1.28.json)
- [通知中心实现说明](docs/notification-center-1.1.30.md)

`master` 为稳定分支，`dev` 为集成分支，功能使用 `feature/<name>` 或 `codex/<name>` 分支。
