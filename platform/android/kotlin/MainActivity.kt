package br.com.julio.aulas

import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Rational
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var canal: MethodChannel? = null

    /** Último retorno do login do pCloud ainda não lido pelo app. */
    private var retornoLogin: String? = null

    /** Entrar sozinho na janela flutuante ao sair do app (enquanto um vídeo toca). */
    private var pipAuto = false
    private var proporcao = Rational(16, 9)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        guardarRetorno(intent)
        pedirPermissaoNotificacao()
    }

    /** Sem a permissão de notificação (Android 13+), os controles não aparecem na barra nem na tela de bloqueio. */
    private fun pedirPermissaoNotificacao() {
        if (Build.VERSION.SDK_INT >= 33) {
            val p = "android.permission.POST_NOTIFICATIONS"
            if (checkSelfPermission(p) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                try {
                    requestPermissions(arrayOf(p), 101)
                } catch (e: Throwable) {
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        guardarRetorno(intent)
    }

    private fun guardarRetorno(i: Intent?) {
        val d = i?.data ?: return
        if (d.scheme == "pace-pcloud") retornoLogin = d.toString()
    }

    private fun limitar(r: Rational): Rational {
        // o Android só aceita entre 1:2,39 e 2,39:1
        val v = r.toDouble()
        return when {
            v > 2.39 -> Rational(239, 100)
            v < 1 / 2.39 -> Rational(100, 239)
            else -> r
        }
    }

    private fun parametros(): PictureInPictureParams? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        val b = PictureInPictureParams.Builder().setAspectRatio(limitar(proporcao))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            b.setAutoEnterEnabled(pipAuto)
            b.setSeamlessResizeEnabled(true)
        }
        return b.build()
    }

    private fun entrarNaJanela(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        if (!packageManager.hasSystemFeature("android.software.picture_in_picture")) return false
        return try {
            enterPictureInPictureMode(parametros()!!)
        } catch (e: Throwable) {
            false
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Android 12+ entra sozinho (setAutoEnterEnabled); antes disso, entra aqui
        if (pipAuto && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            entrarNaJanela()
        }
    }

    override fun onPictureInPictureModeChanged(naJanela: Boolean, novaConfig: Configuration) {
        super.onPictureInPictureModeChanged(naJanela, novaConfig)
        canal?.invokeMethod("pip", naJanela)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val c = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aulas/nativo")
        canal = c
        c.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "openUrl" -> {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            result.success(true)
                        } catch (e: Throwable) {
                            result.success(false)
                        }
                    }
                    "takeOAuthResult" -> {
                        val r = retornoLogin
                        retornoLogin = null
                        result.success(r)
                    }
                    "network" -> {
                        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                        val caps = cm.getNetworkCapabilities(cm.activeNetwork)
                        result.success(
                            when {
                                caps == null || !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) -> "none"
                                cm.isActiveNetworkMetered -> "mobile"
                                else -> "wifi"
                            }
                        )
                    }
                    "autoPip" -> {
                        val a = call.arguments as Map<*, *>
                        pipAuto = a["on"] == true
                        val w = (a["w"] as Number).toInt()
                        val h = (a["h"] as Number).toInt()
                        if (w > 0 && h > 0) proporcao = Rational(w, h)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            try {
                                setPictureInPictureParams(parametros()!!)
                            } catch (e: Throwable) {
                            }
                        }
                        result.success(null)
                    }
                    "enterPip" -> {
                        val a = call.arguments as Map<*, *>
                        val w = (a["w"] as Number).toInt()
                        val h = (a["h"] as Number).toInt()
                        if (w > 0 && h > 0) proporcao = Rational(w, h)
                        result.success(entrarNaJanela())
                    }
                    "getBrightness" -> {
                        val b = window.attributes.screenBrightness
                        if (b >= 0) {
                            result.success(b.toDouble())
                        } else {
                            val s = android.provider.Settings.System.getInt(contentResolver, android.provider.Settings.System.SCREEN_BRIGHTNESS, 128)
                            result.success(s / 255.0)
                        }
                    }
                    "setBrightness" -> {
                        val v = (call.arguments as Number).toFloat()
                        val p = window.attributes
                        p.screenBrightness = v.coerceIn(0.01f, 1f)
                        window.attributes = p
                        result.success(null)
                    }
                    "getVolume" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        result.success(if (max > 0) am.getStreamVolume(AudioManager.STREAM_MUSIC).toDouble() / max else 0.5)
                    }
                    "setVolume" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        val v = (call.arguments as Number).toDouble()
                        am.setStreamVolume(AudioManager.STREAM_MUSIC, Math.round(v * max).toInt(), 0)
                        result.success(null)
                    }
                    "keepScreenOn" -> {
                        if (call.arguments == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    "webCookies" -> {
                        result.success(android.webkit.CookieManager.getInstance().getCookie(call.arguments as String))
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Throwable) {
                result.error("erro", e.message, null)
            }
        }
    }
}
