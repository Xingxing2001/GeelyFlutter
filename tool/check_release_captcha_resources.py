"""Check the actual APK, including resources dynamically referenced by the SDK."""
from pathlib import Path
import subprocess,sys,re
apk=Path(sys.argv[1]) if len(sys.argv)>1 else Path('build/app/outputs/flutter-apk/app-release.apk')
import os
import shutil
sdk = Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or (Path.home() / 'Library/Android/sdk'))
candidates = sorted((sdk / 'build-tools').glob('*/aapt2'), reverse=True)
aapt = Path(shutil.which('aapt2')) if shutil.which('aapt2') else (candidates[0] if candidates else sdk / 'build-tools/aapt2')
text=subprocess.check_output([str(aapt),'dump','resources',str(apk)],text=True)
required=['gt4_device_not_supported','gt4_parameter_config_error','gt4_user_cancel','gt4_web_callback_error','gt4_web_view_load_error','gt4_web_view_load_timeout','gt4_web_view_ssl_error','gt4_captcha_dialog_style']
present=set(re.findall(r'\b(?:string|style)/(gt4_\w+)\b',text))
missing=[name for name in required if name not in present]
if missing:raise SystemExit('FAIL: release APK is missing dynamically loaded captcha resources: '+', '.join(missing))
print('PASS: all 8 dynamically loaded GeeTest resources are present in the APK')
