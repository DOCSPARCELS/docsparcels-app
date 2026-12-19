package com.docsparcels.docsparcels_app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.opengl.Matrix
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.ar.core.ArCoreApk
import com.google.ar.core.Config
import com.google.ar.core.Coordinates2d
import com.google.ar.core.DepthPoint
import com.google.ar.core.Frame
import com.google.ar.core.Plane
import com.google.ar.core.Point
import com.google.ar.core.Session
import com.google.ar.core.TrackingState
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10
import kotlin.math.sqrt

/**
 * Nota 643: misura della scatola con ARCore. Come su iPhone (ios/Runner/MisuraScatola.swift) qui ci sono solo
 * la fotocamera, il punto del mondo sotto il dito e dove i punti toccati si vedono a ogni fotogramma:
 * disegno, testi e calcolo delle misure stanno in Dart.
 */
class MisuraScatola(private val activity: Activity, motore: FlutterEngine) {
    private val principale = Handler(Looper.getMainLooper())
    private var attesaPermesso: MethodChannel.Result? = null
    private var installazioneChiesta = false

    init {
        val messaggero = motore.dartExecutor.binaryMessenger
        MethodChannel(messaggero, "docsparcels/misura").setMethodCallHandler { chiamata, esito ->
            when (chiamata.method) {
                "stato" -> stato(esito, 0)
                "prepara" -> prepara(esito)
                else -> esito.notImplemented()
            }
        }
        motore.platformViewsController.registry.registerViewFactory(
            "docsparcels/misura_vista",
            object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
                override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
                    VistaMisura(activity, viewId, messaggero)
            })
    }

    /** Il telefono e' fra quelli di ARCore? La prima volta la risposta puo' arrivare dopo un attimo. */
    private fun stato(esito: MethodChannel.Result, volte: Int) {
        val c = try {
            ArCoreApk.getInstance().checkAvailability(activity)
        } catch (e: Exception) {
            Log.w(NOME, "ARCore non disponibile", e)
            ArCoreApk.Availability.UNKNOWN_ERROR
        }
        if (c.isTransient && volte < 15) {
            principale.postDelayed({ stato(esito, volte + 1) }, 200)
            return
        }
        esito.success(mapOf("disponibile" to c.isSupported, "lidar" to false))
    }

    private fun prepara(esito: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            if (attesaPermesso != null) {
                esito.success("errore")
                return
            }
            attesaPermesso = esito
            ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.CAMERA), RICHIESTA)
            return
        }
        servizi(esito)
    }

    fun permesso(richiesta: Int, esiti: IntArray) {
        if (richiesta != RICHIESTA) return
        val esito = attesaPermesso ?: return
        attesaPermesso = null
        if (esiti.firstOrNull() == PackageManager.PERMISSION_GRANTED) servizi(esito) else esito.success("permesso")
    }

    /** Google Play Services for AR: se manca o e' vecchio il telefono propone di installarlo. */
    private fun servizi(esito: MethodChannel.Result) {
        try {
            when (ArCoreApk.getInstance().requestInstall(activity, !installazioneChiesta)) {
                ArCoreApk.InstallStatus.INSTALL_REQUESTED -> {
                    installazioneChiesta = true
                    esito.success("installa")
                }
                else -> {
                    installazioneChiesta = false
                    esito.success("ok")
                }
            }
        } catch (e: Exception) {
            installazioneChiesta = false
            Log.w(NOME, "Servizi per la realtà aumentata non pronti", e)
            esito.success("errore")
        }
    }

    companion object {
        const val NOME = "MisuraScatola"
        const val RICHIESTA = 643
    }
}

private class VistaMisura(private val activity: Activity, id: Int, messaggero: BinaryMessenger) :
    PlatformView, GLSurfaceView.Renderer, MethodChannel.MethodCallHandler {

    private val canale = MethodChannel(messaggero, "docsparcels/misura_vista_$id")
    private val principale = Handler(Looper.getMainLooper())
    private val vista = GLSurfaceView(activity)
    private val densita = activity.resources.displayMetrics.density
    private var sessione: Session? = null
    private var attiva = false

    // usati solo dal thread del disegno (i tocchi ci arrivano con queueEvent)
    private val punti = ArrayList<FloatArray>()
    private var fotogramma: Frame? = null
    private var texture = 0
    private var programma = 0
    private var largo = 0
    private var alto = 0
    private var ultimoInvio = 0L

    init {
        canale.setMethodCallHandler(this)
        vista.preserveEGLContextOnPause = true
        vista.setEGLContextClientVersion(2)
        vista.setEGLConfigChooser(8, 8, 8, 8, 16, 0)
        vista.setRenderer(this)
        vista.renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
        avvia()
    }

    override fun getView(): View = vista

    private fun avvia() {
        if (attiva) return
        try {
            val s = sessione ?: Session(activity).also { nuova ->
                val c = Config(nuova)
                c.planeFindingMode = Config.PlaneFindingMode.HORIZONTAL_AND_VERTICAL
                c.focusMode = Config.FocusMode.AUTO
                c.updateMode = Config.UpdateMode.LATEST_CAMERA_IMAGE
                c.lightEstimationMode = Config.LightEstimationMode.DISABLED
                if (nuova.isDepthModeSupported(Config.DepthMode.AUTOMATIC)) c.depthMode = Config.DepthMode.AUTOMATIC
                nuova.configure(c)
                sessione = nuova
            }
            s.resume()
            attiva = true
            vista.onResume()
        } catch (e: Exception) {
            Log.e(MisuraScatola.NOME, "Fotocamera non avviata", e)
            principale.post { canale.invokeMethod("errore", if (e is SecurityException) "permesso" else "errore") }
        }
    }

    private fun ferma() {
        if (!attiva) return
        attiva = false
        // prima si ferma il disegno, poi la sessione: al contrario update() cadrebbe
        vista.onPause()
        sessione?.pause()
    }

    override fun dispose() {
        canale.setMethodCallHandler(null)
        ferma()
        sessione?.close()
        sessione = null
    }

    override fun onMethodCall(chiamata: MethodCall, esito: MethodChannel.Result) {
        when (chiamata.method) {
            "tocca" -> {
                val x = (chiamata.argument<Double>("x") ?: 0.0).toFloat() * densita
                val y = (chiamata.argument<Double>("y") ?: 0.0).toFloat() * densita
                if (!attiva) {
                    esito.success(false)
                    return
                }
                vista.queueEvent {
                    val p = if (punti.size < 4) punto(x, y) else null
                    if (p != null) punti.add(p)
                    principale.post { esito.success(p != null) }
                }
            }
            "azzera" -> {
                vista.queueEvent { punti.clear() }
                esito.success(null)
            }
            "pausa" -> {
                ferma()
                esito.success(null)
            }
            "riprendi" -> {
                avvia()
                esito.success(null)
            }
            else -> esito.notImplemented()
        }
    }

    /**
     * Il punto del mondo sotto il dito. Sull'angolo di una scatola basta un capello e si prende lo sfondo
     * dietro: si guarda anche tutto intorno e vale la superficie piu' vicina alla fotocamera.
     */
    private fun punto(x: Float, y: Float): FloatArray? {
        val f = fotogramma ?: return null
        if (f.camera.trackingState != TrackingState.TRACKING) return null
        val occhio = f.camera.pose.translation
        var centro: FloatArray? = null
        var vicino: FloatArray? = null
        var minima = Float.MAX_VALUE
        for ((dx, dy) in INTORNO) {
            val colpo = f.hitTest(x + dx * densita, y + dy * densita).firstOrNull { h ->
                val t = h.trackable
                (t is Plane && t.isPoseInPolygon(h.hitPose)) || t is DepthPoint ||
                    (t is Point && t.orientationMode == Point.OrientationMode.ESTIMATED_SURFACE_NORMAL)
            } ?: continue
            val p = colpo.hitPose.translation
            if (dx == 0f && dy == 0f) centro = p
            val d = distanza(occhio, p)
            if (d < minima) {
                minima = d
                vicino = p
            }
        }
        if (vicino == null || minima < 0.05f || minima > 8f) return null
        val verso = centro ?: return vicino
        val lungo = distanza(occhio, verso)
        return FloatArray(3) { occhio[it] + (verso[it] - occhio[it]) / lungo * minima }
    }

    private fun distanza(a: FloatArray, b: FloatArray): Float {
        val x = a[0] - b[0]
        val y = a[1] - b[1]
        val z = a[2] - b[2]
        return sqrt(x * x + y * y + z * z)
    }

    // ---------------------------------------------------------------- disegno della fotocamera

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        GLES20.glClearColor(0f, 0f, 0f, 1f)
        val t = IntArray(1)
        GLES20.glGenTextures(1, t, 0)
        texture = t[0]
        val tipo = GLES11Ext.GL_TEXTURE_EXTERNAL_OES
        GLES20.glBindTexture(tipo, texture)
        GLES20.glTexParameteri(tipo, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(tipo, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(tipo, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(tipo, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
        programma = GLES20.glCreateProgram()
        for ((genere, codice) in listOf(GLES20.GL_VERTEX_SHADER to VERTICI, GLES20.GL_FRAGMENT_SHADER to COLORI)) {
            val s = GLES20.glCreateShader(genere)
            GLES20.glShaderSource(s, codice)
            GLES20.glCompileShader(s)
            GLES20.glAttachShader(programma, s)
        }
        GLES20.glLinkProgram(programma)
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        largo = width
        alto = height
        GLES20.glViewport(0, 0, width, height)
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        val s = sessione ?: return
        if (!attiva || largo == 0) return
        try {
            @Suppress("DEPRECATION")
            s.setDisplayGeometry(activity.windowManager.defaultDisplay.rotation, largo, alto)
            s.setCameraTextureName(texture)
            val f = s.update()
            fotogramma = f
            if (f.timestamp != 0L) sfondo(f)
            manda(f)
        } catch (e: Exception) {
            Log.w(MisuraScatola.NOME, "Fotogramma saltato", e)
        }
    }

    private val schermo = buffer(floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f))
    private val ritaglio = buffer(FloatArray(8))

    private fun buffer(v: FloatArray): FloatBuffer =
        ByteBuffer.allocateDirect(v.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer().apply {
            put(v)
            position(0)
        }

    private fun sfondo(f: Frame) {
        schermo.position(0)
        ritaglio.position(0)
        f.transformCoordinates2d(
            Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES, schermo, Coordinates2d.TEXTURE_NORMALIZED, ritaglio)
        schermo.position(0)
        ritaglio.position(0)
        GLES20.glDisable(GLES20.GL_DEPTH_TEST)
        GLES20.glUseProgram(programma)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture)
        GLES20.glUniform1i(GLES20.glGetUniformLocation(programma, "foto"), 0)
        val posto = GLES20.glGetAttribLocation(programma, "posto")
        val dove = GLES20.glGetAttribLocation(programma, "dove")
        GLES20.glVertexAttribPointer(posto, 2, GLES20.GL_FLOAT, false, 0, schermo)
        GLES20.glVertexAttribPointer(dove, 2, GLES20.GL_FLOAT, false, 0, ritaglio)
        GLES20.glEnableVertexAttribArray(posto)
        GLES20.glEnableVertexAttribArray(dove)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glDisableVertexAttribArray(posto)
        GLES20.glDisableVertexAttribArray(dove)
    }

    private fun manda(f: Frame) {
        val ora = System.currentTimeMillis()
        if (ora - ultimoInvio < 30) return
        ultimoInvio = ora
        val mondo = ArrayList<Double>()
        val sullo = ArrayList<Double>()
        if (punti.isNotEmpty()) {
            val vistaM = FloatArray(16)
            val proiezione = FloatArray(16)
            val insieme = FloatArray(16)
            f.camera.getViewMatrix(vistaM, 0)
            f.camera.getProjectionMatrix(proiezione, 0, 0.05f, 20f)
            Matrix.multiplyMM(insieme, 0, proiezione, 0, vistaM, 0)
            for (p in punti) {
                val c = FloatArray(4)
                Matrix.multiplyMV(c, 0, insieme, 0, floatArrayOf(p[0], p[1], p[2], 1f), 0)
                val davanti = c[3] > 0.001f
                mondo.addAll(p.map { it.toDouble() })
                sullo.add(if (davanti) (c[0] / c[3] + 1) / 2.0 * largo / densita else 0.0)
                sullo.add(if (davanti) (1 - c[1] / c[3]) / 2.0 * alto / densita else 0.0)
                sullo.add(if (davanti) 1.0 else 0.0)
            }
        }
        val dati = mapOf(
            "segue" to (f.camera.trackingState == TrackingState.TRACKING), "mondo" to mondo, "schermo" to sullo)
        principale.post { if (attiva) canale.invokeMethod("punti", dati) }
    }

    companion object {
        private val INTORNO = listOf(
            0f to 0f, -7f to 0f, 7f to 0f, 0f to -7f, 0f to 7f, -5f to -5f, 5f to -5f, -5f to 5f, 5f to 5f)
        private const val VERTICI =
            "attribute vec4 posto; attribute vec2 dove; varying vec2 v; void main() { gl_Position = posto; v = dove; }"
        private const val COLORI =
            "#extension GL_OES_EGL_image_external : require\nprecision mediump float; varying vec2 v; " +
                "uniform samplerExternalOES foto; void main() { gl_FragColor = texture2D(foto, v); }"
    }
}
