# 星越 · GeelyFlutter

面向车主的 Flutter 客户端，Android 与 iOS 共用界面，设备直接访问吉利服务，不依赖自建后端。

## 当前功能

- 短信验证码登录、Android 原生极验验证、会话续期与失效清理，登录数据使用系统安全存储。
- 爱车仪表、车辆切换、官方车况、胎压健康示意图、门窗、空调、座椅和寻车。
- 底部左右滑动车锁，完整滑动后确认；模型车门同时支持锁定/解锁状态图标。
- 远程指令确认、提交前车况与权限检查、结果轮询、驾驶中禁用和指令记录。
- 高德地图、官方车辆定位、真实行车日志及轨迹、速度曲线和旅程回顾。
- 官方头像昵称、车辆分享、消息、本机围栏、保养提醒。
- 加油提示、费用账本、加满区间油耗与百公里油费、支出图表。
- 跟随系统/浅色/深色、隐藏车辆模型。

车控会操作真实车辆。自动测试使用独立测试数据，不向真实车辆发送开锁、空调、车窗、鸣笛或授权指令。

## 开发环境

- Flutter stable；Dart SDK >= 3.10。
- Android SDK（工程配置见 `android/`），JDK 21。
- iOS 构建需要 macOS、Xcode 和相应签名配置。iOS 真机与原生验证码能力尚未完成验证。

```sh
python3 tool/setup_local_config.py
flutter pub get
```

随后填写两个本地配置文件：

| 文件 | 内容 |
| --- | --- |
| `assets/connection.json` | 自己有权使用的接口头、签名材料与车辆标识加密配置 |
| `assets/maps/config.json` | 高德 JS API Key、安全码及 Web 服务 Key |

模板仅提供结构，不含可用签名或密钥。真实配置、账号会话、签名证书和安装包不提交到 Git；初始化脚本不会覆盖已有配置。请勿把手机验证码、登录 Token 或私有接口配置写进源码、Issue 或提交记录。

```sh
flutter analyze
flutter test
flutter run -d <device-id>
flutter build apk --release --target-platform android-arm64
python3 tool/check_release_captcha_resources.py build/app/outputs/flutter-apk/app-release.apk
node tool/check_map_track.js
```

`REVIEW_SHOTS=true` 的截图测试使用本地字体环境；常规测试不依赖这些截图路径。集成测试只用于隔离测试设备，Flutter 测试工具可能移除测试应用，不要在保存重要本机记录的日常手机上运行集成测试。

## 数据与状态

- 官方车辆、行程和轨迹由吉利服务返回，缺失值不补造。
- 加油检测仅在同步到有效新车况时比较同车油量，增加至少 5 个百分点后提示录入；不声称 App 关闭后持续监测。
- 实测油耗按两次加满之间的加油升数与里程差计算；未闭合区间显示未知。
- 账本、展示选择和围栏等本机数据按账号与 VIN 隔离。退出登录会清除本机数据，需保留的记录请先导出。
- 外观展示与真实车况分别处理，展示预览不会发送车辆控制请求。

## 分支约定

- `master`：稳定基线。
- `dev`：集成开发。
- `feature/<name>`：功能开发，例如 `feature/lock-slider`。

Git 不支持同时存在 `dev` 和 `dev/xxx` 分支，因此功能分支使用 `feature/` 前缀。
