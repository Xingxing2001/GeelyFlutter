# 原生验证 SDK 兼容性验证

目标：验证极验 Android 原生 SDK 能否使用吉利返回的验证配置，并把返回凭据提交吉利官方校验。测试不调用短信发送、不登录、不执行车辆操作。

## 来源

- 极验官方 Android 接入文档：https://docs.geetest.com/gt4/deploy/client/android
- 极验官方 Android API：https://docs.geetest.com/gt4/apirefer/api/android
- 极验官方 Flutter 插件：https://github.com/GeeTeam/gt4_flutter_plugin
- pub.dev 官方插件 0.1.6：https://pub.dev/packages/gt4_flutter_plugin
- iOS 接入文档：https://docs.geetest.com/gt4/deploy/client/ios

使用极验官方 Flutter 插件公开分发的 `geetest_captcha_android_v1.8.9_20250529.aar`，没有从吉利安装包抽取 SDK 用于编译。AAR SHA256 为 `96fb3827bf164fa1c8d60a39d400c3945d924099ff41e6c3f825027eca4d42d3`。对应插件的 MIT 授权文本保留在 `docs/licenses/gt4_flutter_plugin-MIT.txt`。

## 静态证据

用户提供的吉利官方包包含 `com.geetest.captcha.GTCaptcha4Client`，版本方法返回 1.8.9。SDK 支持 `setResourcePath`、`setApiServers`、`setStaticServers`。

吉利验证配置返回：`captchaId`、`apiServer`、`staticServer`、`resourcePath`。资源路径为 `https://captcha4.geely.com/www/gt4-index.html`，API 为 `https://captcha4.geely.com`，静态资源为 `https://captcha4.geely.com/www/js/`。账号配置值和验证凭据未写入本文。

## 运行验证

- 新的本机签名配置查询：成功。
- Android SDK 1.8.9 编译：成功。
- Flutter → Kotlin MethodChannel 初始化 SDK：成功。
- 吉利专用资源与接口配置：已加载，已实际显示图形挑战。
- 取消、凭据字段完整性、只校验而不发送短信：自动测试覆盖。
- 用户手动完成挑战 → 官方校验：已通过。Android SDK 返回四项验证凭据，吉利 `geeTestV4/validate` 返回 pass=true 及非空 certifyId。没有发送短信。
- Android 产品登录页已切换到该原生弹层，后续短信与登录仍走现有官方接口。iOS 保留原流程，未声称完成原生 SDK 运行验证。

模拟器最初 DNS 失效，重新以显式 DNS 启动后恢复；这是测试环境问题，不作为 SDK 不兼容结论。

SDK 内部依赖系统 WebView 渲染挑战，原生接入改善的是窗口、加载、回调和生命周期。不能保证完全无 WebView，也不会跳过官方人机验证。

iOS 文档与官方 Flutter 插件提供原生接入入口，但当前 Mac 没有 Xcode，未完成 iOS 编译和真机验证。

## 测试程序

`tool/native_captcha_probe.dart` 是隔离验证入口，不是产品登录入口。只调用 `captchaConfig` 和 `validateCaptcha`，不会调用 `sendSms`。测试页不会显示或持久保存凭据，仅输出阶段与通过/失败状态。
