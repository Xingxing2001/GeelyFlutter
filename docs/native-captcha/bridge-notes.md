# 原生桥接实现说明

Flutter `NativeCaptcha.verify` → MethodChannel `xingyue/native_captcha` → Android `GTCaptcha4Client`。

使用原生 SDK 而未直接调用官方 Flutter 包的原因：SDK 桥接需要完整的 Future 完成、用户取消、超时、生命周期销毁和日志控制。当前桥接为 SDK 方法提供明确的成功/失败结果；不把未完成的 MethodChannel 调用留作悬空请求。

限制同时只能有一个验证；SDK 错误回传简短错误码，取消返回空值。成功只返回四项验证字段给内存中的客户端，不落盘、不打印验证内容。SDK 日志关闭；Activity 销毁时关闭 pending Future 并销毁 SDK。加载域名只接受吉利已核验的配置。

本次原生测试不提交手机号、不调用短信端点；`validateCaptcha` 从 `sendSms` 中单独拆分出来，仅执行服务端二次校验。主登录页仍在图形验证成功后才调用原有 `sendSms`。
