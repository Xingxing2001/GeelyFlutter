# 0.3.6 发布版验证码启动修复

## 原因

0.3.5 发布 APK 中缺失 GeeTest 按名称动态查找的 `gt4_*` 字符串与对话框主题。实际设备日志显示 `ID.getIdentifier resource: gt4_web_callback_error, type: string, undefined` 以及 `Invalid resource ID 0x00000000`。此前调试版验证通过，未覆盖发布版资源裁剪，是验收遗漏。

## 修复

`android/app/src/main/res/raw/geetest_keep.xml` 通过 `tools:keep` 保留 `@string/gt4_*` 和 `@style/gt4_*`。保留资源裁剪功能，不全局关闭优化。启动异常仅记录异常类名，不输出验证凭据或会话。

新增 `tool/check_release_captcha_resources.py`，对实际 APK 资源表检查7项字符串及1项主题。旧0.3.5负对照检查失败，新发布测试 APK 和最终0.3.6主入口 APK 均通过。首版脚本匹配格式有误，经前端审查发现并修正后复测。

## 运行验证

使用 `--release` 构建的隔离测试入口真实显示 SDK 原生挑战，验证取消和再次启动。随后 SDK 回传凭据，吉利校验成功并返回非空 certifyId。设备日志 09:17:21 报告 `official_validation_pass=true certify_id_present=true`。未发送短信，未执行车辆操作。

最终恢复正常产品入口，版本0.3.6、versionCode10，签名验证及APK动态资源检查通过。静态分析及原生桥接/登录布局的7项相关自动测试通过。

前端工程和UI工程两项独立AI代理复查均通过。UI没有改样式；确认发布弹层主题、挑战、关闭与刷新入口完整，启动错误/取消会恢复按钮状态。此轮不宣称重新完成短信登录端到端测试。
