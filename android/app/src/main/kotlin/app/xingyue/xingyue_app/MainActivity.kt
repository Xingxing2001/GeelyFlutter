package app.xingyue.xingyue_app

import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Handler
import android.util.Log
import android.os.Looper
import com.geetest.captcha.GTCaptcha4Client
import com.geetest.captcha.GTCaptcha4Config
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var appearanceChannel: MethodChannel? = null
    private fun systemAppearance(): String = if ((resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES) "dark" else "light"
    private var captcha: GTCaptcha4Client? = null
    private var pending: MethodChannel.Result? = null
    private var channel: MethodChannel? = null
    private val handler = Handler(Looper.getMainLooper())
    private var expiry: Runnable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        appearanceChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "xingyue/appearance")
        appearanceChannel!!.setMethodCallHandler { call, result ->
            if (call.method == "brightness") result.success(systemAppearance()) else result.notImplemented()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"xingyue/apps").setMethodCallHandler { call, result ->
            if(call.method=="icons") result.success(launcherIcons(call.argument<List<String>>("packages") ?: emptyList()))
            else result.notImplemented()
        }
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"xingyue/native_captcha")
        channel!!.setMethodCallHandler { call, result ->
            when(call.method) {
                "version" -> result.success(GTCaptcha4Client.getVersion())
                "verify" -> {
                    if(pending!=null) { result.error("busy","验证正在进行",null);return@setMethodCallHandler }
                    val id = call.argument<String>("captchaId")
                    val api = call.argument<String>("apiServer")
                    val resource = call.argument<String>("resourcePath")
                    if(id.isNullOrBlank() || api!="https://captcha4.geely.com" || resource!="https://captcha4.geely.com/www/gt4-index.html") {
                        result.error("config","验证服务配置不受支持",null);return@setMethodCallHandler
                    }
                    pending=result
                    try {
                        val supported=GTCaptcha4Client.isSupportWebView(this)
                        if(supported.first!=true){finishError("unsupported","系统验证组件不可用");return@setMethodCallHandler}
                        captcha?.destroy()
                        captcha=GTCaptcha4Client.getClient(this)
                        captcha!!.setLogEnable(false)
                        val config=GTCaptcha4Config.Builder()
                            .setDebug(false).setLanguage("zho").setTimeOut(15000)
                            .setCanceledOnTouchOutside(true)
                            .setApiServers(arrayOf("captcha4.geely.com"))
                            .setStaticServers(arrayOf("captcha4.geely.com/www/js/"))
                            .setResourcePath(resource)
                            .setParams(mapOf<String,Any>("protocol" to "https://","displayMode" to 1,"hideSuccess" to true))
                            .build()
                        captcha!!.init(id,config)
                            .addOnSuccessListener { success,response ->
                                if(success) {
                                    try {
                                        val json=JSONObject(response)
                                        val keys=listOf("pass_token","lot_number","gen_time","captcha_output")
                                        val values=keys.associateWith { json.optString(it) }
                                        if(values.values.any { it.isBlank() }) {finishError("proof","验证返回数据不完整")}
                                        else {val reply=pending;pending=null;cancelExpiry();reply?.success(values)}
                                    } catch(_:Exception) {finishError("proof","验证返回数据异常")}
                                }
                            }
                            .addOnFailureListener { response ->
                                try {
                                    val json=JSONObject(response)
                                    val code=json.optString("code")
                                    if(code.endsWith("60")) {finishError("cancelled","已取消验证")}
                                    else {finishError("sdk_error","验证加载失败（$code），请重试")}
                                } catch(_:Exception) {finishError("sdk_error","验证加载失败，请重试")}
                            }
                            .addOnWebViewShowListener { channel?.invokeMethod("shown",null) }
                        expiry=Runnable {
                            finishError("timeout","验证已超时，请重试")
                            try{captcha?.cancel()}catch(_:Exception){}
                        }.also {handler.postDelayed(it,120000)}
                        captcha!!.verifyWithCaptcha()
                    } catch(error:Exception) {
                        Log.e("XingyueCaptcha", "SDK startup failed: " + error.javaClass.simpleName)
                        finishError("sdk_error","验证组件启动失败，请重试")
                    }
                }
                "cancel" -> {
                    finishError("cancelled","已取消验证")
                    try{captcha?.cancel()}catch(_:Exception){}
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
    /** Launcher icons of the installed packages, as PNG. Absent means not installed. */
    private fun launcherIcons(packages: List<String>): Map<String, ByteArray> {
        val icons = HashMap<String, ByteArray>()
        for (name in packages) {
            try {
                val icon = packageManager.getApplicationIcon(name)
                val size = 168
                val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                icon.setBounds(0, 0, size, size)
                icon.draw(Canvas(bitmap))
                val png = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, png)
                bitmap.recycle()
                icons[name] = png.toByteArray()
            } catch (_: Exception) {
                // Not installed.
            }
        }
        return icons
    }
    private fun cancelExpiry(){expiry?.let{handler.removeCallbacks(it)};expiry=null}
    private fun finishError(code:String,message:String){val reply=pending;pending=null;cancelExpiry();reply?.error(code,message,null)}
    override fun onConfigurationChanged(newConfig:Configuration){
        super.onConfigurationChanged(newConfig)
        appearanceChannel?.invokeMethod("changed", systemAppearance())
        captcha?.configurationChanged(newConfig)
    }
    override fun onResume() {
        super.onResume()
        appearanceChannel?.invokeMethod("changed", systemAppearance())
    }
    override fun onDestroy(){finishError("cancelled","验证页面已关闭");try{captcha?.destroy()}catch(_:Exception){};channel?.setMethodCallHandler(null);channel=null;super.onDestroy()}
}
