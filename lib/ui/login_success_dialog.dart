import 'package:material_ui/material_ui.dart';
import 'feedback.dart';

DialogRoute<void> loginSuccessRoute(BuildContext context, {String? account}) =>
    DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AppDialog(
        title: '登录成功',
        message: account == null ? '已连接吉利账号，可以查看你的爱车了。' : '$account\n已连接吉利账号',
        action: '开始用车',
        onAction: () => Navigator.pop(dialog),
      ),
    );
