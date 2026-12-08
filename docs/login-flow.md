# 短信登录实现

当前使用单页短信验证码登录，不提供运营商一键登录。运营商本机号码认证需要相应 SDK、应用资质及鉴权接入，现有实现没有这条链路。

1. 用户输入手机号，同意登录说明和数据隐私约定。
2. 客户端独立签名 GET `/api/v1/security/config?type=GEE_TEST_V4` 获取 `captchaId` 与验证服务地址。
3. Android 通过本机 MethodChannel 调用极验官方 Android SDK 1.8.9，以吉利返回的 `resourcePath`、API 与静态资源域名加载原生弹层；SDK 内部仍使用系统 WebView。iOS 暂保留内嵌 WebView。人机验证由用户手动完成，不自动识图或代填。
4. 组件成功后通过 JS 通道返回 `pass_token`、`lot_number`、`gen_time`、`captcha_output`。Flutter 转换字段并提交 POST `/api/v1/security/geeTestV4/validate` 给吉利服务，服务返回 `pass=true` 与 `certifyId`。
5. POST `/api/v1/message/sendSmsCode` 提交 `mobile`、`certifyId`、`scene=login`，由吉利发送真实短信。客户端仅做 60 秒重发倒计时，实际频次和有效期以服务端为准。
6. 用户输入短信验证码。客户端 POST `/api/v2/userCenter/login/useCode` 提交 `phone`、`identifyCode`，由吉利校验短信验证码并签发账号会话。
7. GET `/auth/accessCode` 获取授权码，POST `/ms-midground-user/api/v1.0/user/auth/get/token` 交换车辆会话，读取车辆列表和最新状态。
8. 会话通过系统安全存储保存：Android Keystore 支持的加密存储 / iOS Keychain。账号和车辆会话分别续期，不把验证码或会话输出到日志。

账号网关和车辆网关分别执行现有 HMAC-SHA256 签名；每次生成新 nonce、时间戳。验证码是否正确由官方服务器判断，本地只校验输入格式。JS 组件及登录过程无需本机官方 App 代发，也没有自建服务器。

验证边界：之前已在隔离模拟器完成用户手动图形验证与短信登录，并读取真实车况。后续原生 SDK 兼容性测试已在 Android 完成：用户手动验证、SDK 返回凭据、吉利二次校验通过。该测试未发送短信。运营商免短信一键登录未接入。
