package com.gestura.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Locale
import java.util.concurrent.Executors
import kotlin.math.max

class MainActivity : FlutterActivity() {
    companion object {
        private const val LOCATION_CHANNEL = "com.gestura.app/location"
        private const val MEDIA_CHANNEL = "com.gestura.app/media"
        private const val SPEECH_CHANNEL = "com.gestura.app/speech"
        private const val LOCATION_PERMISSION_REQUEST = 4102
        private const val PICK_IMAGE_REQUEST = 4103
        private const val SPEECH_RECOGNIZE_REQUEST = 4104
    }

    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingSpeechResult: MethodChannel.Result? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasLocationPermission())
                    "detectLocation" -> handleDetectLocation(result)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickImage" -> handlePickImage(result)
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SPEECH_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> handleSpeak(call.argument<String>("text") ?: "", result)
                    "stopSpeaking" -> {
                        runCatching { tts?.stop() }
                        result.success(null)
                    }
                    "listen" -> handleListen(result)
                    else -> result.notImplemented()
                }
            }
    }

    // ---- Two-Way Speech (TTS & Speech-to-Text) ----

    private fun handleSpeak(text: String, result: MethodChannel.Result) {
        val clean = text.trim()
        if (clean.isEmpty()) {
            result.success(false)
            return
        }

        fun speakNow(engine: TextToSpeech) {
            val code = engine.speak(clean, TextToSpeech.QUEUE_FLUSH, null, "gestura_tts")
            result.success(code == TextToSpeech.SUCCESS)
        }

        val current = tts
        if (current != null && ttsReady) {
            speakNow(current)
            return
        }

        var completed = false
        tts = TextToSpeech(applicationContext) { status ->
            mainHandler.post {
                if (completed) return@post
                completed = true
                if (status != TextToSpeech.SUCCESS) {
                    ttsReady = false
                    result.error("tts_unavailable", "Suara baca (TTS) belum tersedia di perangkat.", null)
                    return@post
                }
                val engine = tts ?: return@post
                val idLocale = Locale("id", "ID")
                val langRes = engine.setLanguage(idLocale)
                if (langRes == TextToSpeech.LANG_MISSING_DATA || langRes == TextToSpeech.LANG_NOT_SUPPORTED) {
                    engine.language = Locale.getDefault()
                }
                ttsReady = true
                speakNow(engine)
            }
        }
    }

    private fun handleListen(result: MethodChannel.Result) {
        if (pendingSpeechResult != null) {
            result.error("busy", "Mikrofon masih aktif.", null)
            return
        }
        pendingSpeechResult = result
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "id-ID")
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "id-ID")
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Ucapkan pesan untuk lawan bicara...")
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, SPEECH_RECOGNIZE_REQUEST)
        } catch (e: Exception) {
            pendingSpeechResult = null
            result.error(
                "unavailable",
                "Pengenal suara belum tersedia di perangkat ini. Silakan ketik balasan.",
                null,
            )
        }
    }

    // ---- Photo Picker (Admin Kamus) ----

    private fun handlePickImage(result: MethodChannel.Result) {
        if (pendingImageResult != null) {
            result.error("busy", "Pemilih gambar masih terbuka.", null)
            return
        }
        pendingImageResult = result
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "image/*"
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(
                Intent.createChooser(intent, "Pilih foto isyarat"),
                PICK_IMAGE_REQUEST,
            )
        } catch (e: Exception) {
            pendingImageResult = null
            result.error("unavailable", "Tidak dapat membuka galeri: ${e.message}", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SPEECH_RECOGNIZE_REQUEST) {
            val pending = pendingSpeechResult ?: return
            pendingSpeechResult = null
            if (resultCode != Activity.RESULT_OK) {
                pending.success(null)
                return
            }
            val matches = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
            val transcript = matches?.firstOrNull()?.trim()
            pending.success(if (transcript.isNullOrEmpty()) null else transcript)
            return
        }
        if (requestCode != PICK_IMAGE_REQUEST) return

        val pending = pendingImageResult ?: return
        pendingImageResult = null

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(null)
            return
        }

        ioExecutor.execute {
            val encoded = runCatching { encodeCompressedImage(uri) }.getOrNull()
            mainHandler.post {
                if (encoded == null) {
                    pending.error("decode_failed", "Foto gagal diproses.", null)
                } else {
                    pending.success(encoded)
                }
            }
        }
    }

    private fun encodeCompressedImage(uri: Uri): String? {
        // Baca dimensi terlebih dahulu agar hemat memori
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, bounds)
        }
        val maxDim = max(bounds.outWidth, bounds.outHeight)
        var sampleSize = 1
        while (maxDim / sampleSize > 1024) {
            sampleSize *= 2
        }

        val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
        val bitmap = contentResolver.openInputStream(uri)?.use { stream ->
            BitmapFactory.decodeStream(stream, null, decodeOpts)
        } ?: return null

        val targetMax = 560f
        val scale = minOf(
            targetMax / bitmap.width.toFloat(),
            targetMax / bitmap.height.toFloat(),
            1f,
        )
        val scaled = if (scale < 1f) {
            val matrix = Matrix().apply { postScale(scale, scale) }
            Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        } else {
            bitmap
        }

        val out = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.JPEG, 76, out)
        if (scaled != bitmap) scaled.recycle()
        bitmap.recycle()

        val base64 = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
        return "data:image/jpeg;base64,$base64"
    }

    // ---- High-Accuracy Location Detection ----

    private fun hasLocationPermission(): Boolean {
        val fine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        val coarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
        return fine || coarse
    }

    private fun handleDetectLocation(result: MethodChannel.Result) {
        if (hasLocationPermission()) {
            fetchDeviceLocation(result)
            return
        }

        if (pendingLocationResult != null) {
            result.error("busy", "Permintaan lokasi masih berlangsung.", null)
            return
        }

        pendingLocationResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            LOCATION_PERMISSION_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != LOCATION_PERMISSION_REQUEST) return

        val pending = pendingLocationResult ?: return
        pendingLocationResult = null

        val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
        if (!granted) {
            val shouldAskAgain = ActivityCompat.shouldShowRequestPermissionRationale(
                this,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            )
            pending.success(
                mapOf(
                    "status" to if (shouldAskAgain) {
                        "permission_denied"
                    } else {
                        "permission_permanently_denied"
                    },
                ),
            )
            return
        }

        fetchDeviceLocation(pending)
    }

    @SuppressLint("MissingPermission")
    private fun fetchDeviceLocation(result: MethodChannel.Result) {
        val manager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (manager == null) {
            result.success(mapOf("status" to "unavailable"))
            return
        }

        val providers = buildList {
            if (runCatching { manager.isProviderEnabled(LocationManager.GPS_PROVIDER) }.getOrDefault(false)) {
                add(LocationManager.GPS_PROVIDER)
            }
            if (runCatching { manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER) }.getOrDefault(false)) {
                add(LocationManager.NETWORK_PROVIDER)
            }
        }

        if (providers.isEmpty()) {
            result.success(mapOf("status" to "service_disabled"))
            return
        }

        val bestLastKnown = pickBestLastKnownLocation(manager)
        // Gunakan cache hanya jika sangat baru (< 90 detik) dan akurat (<= 100 m)
        if (bestLastKnown != null && isFreshAndAccurate(bestLastKnown)) {
            resolveAndRespond(bestLastKnown, result)
            return
        }

        var completed = false
        var bestFresh: Location? = null
        var pendingResponses = providers.size
        val activeSignals = mutableListOf<CancellationSignal>()
        val activeListeners = mutableListOf<LocationListener>()

        fun finishWith(location: Location?) {
            if (completed) return
            completed = true
            activeSignals.forEach { runCatching { it.cancel() } }
            activeListeners.forEach { runCatching { manager.removeUpdates(it) } }
            val chosen = pickBetterLocation(location ?: bestFresh, bestLastKnown)
            if (chosen != null) {
                resolveAndRespond(chosen, result)
            } else {
                result.success(mapOf("status" to "unavailable"))
            }
        }

        val timeoutRunnable = Runnable { finishWith(bestFresh) }
        mainHandler.postDelayed(timeoutRunnable, 6500)

        fun onCandidate(candidate: Location?) {
            if (completed) return
            if (candidate != null) {
                bestFresh = pickBetterLocation(candidate, bestFresh)
                // Jika sudah dapat akurasi <= 80 m (mis. GPS lock), langsung selesai
                if (candidate.hasAccuracy() && candidate.accuracy <= 80f) {
                    mainHandler.removeCallbacks(timeoutRunnable)
                    finishWith(bestFresh)
                    return
                }
            }
            pendingResponses--
            if (pendingResponses <= 0 && bestFresh != null) {
                mainHandler.removeCallbacks(timeoutRunnable)
                finishWith(bestFresh)
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            for (provider in providers) {
                val signal = CancellationSignal()
                activeSignals.add(signal)
                try {
                    manager.getCurrentLocation(
                        provider,
                        signal,
                        ContextCompat.getMainExecutor(this),
                    ) { loc -> onCandidate(loc) }
                } catch (_: Exception) {
                    onCandidate(null)
                }
            }
            return
        }

        for (provider in providers) {
            val listener = object : LocationListener {
                override fun onLocationChanged(location: Location) {
                    runCatching { manager.removeUpdates(this) }
                    onCandidate(location)
                }

                @Deprecated("Deprecated in Java")
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                override fun onProviderEnabled(provider: String) {}
                override fun onProviderDisabled(provider: String) {}
            }
            activeListeners.add(listener)
            try {
                @Suppress("DEPRECATION")
                manager.requestSingleUpdate(provider, listener, Looper.getMainLooper())
            } catch (_: Exception) {
                onCandidate(null)
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun pickBestLastKnownLocation(manager: LocationManager): Location? {
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER,
        )
        var best: Location? = null
        for (provider in providers) {
            val candidate = runCatching { manager.getLastKnownLocation(provider) }.getOrNull()
                ?: continue
            best = pickBetterLocation(candidate, best)
        }
        return best
    }

    private fun pickBetterLocation(candidate: Location?, currentBest: Location?): Location? {
        if (candidate == null) return currentBest
        if (currentBest == null) return candidate

        val timeDelta = candidate.time - currentBest.time
        val isMuchNewer = timeDelta > 120_000
        val isMuchOlder = timeDelta < -120_000
        if (isMuchNewer) return candidate
        if (isMuchOlder) return currentBest

        val accDelta = (candidate.accuracy - currentBest.accuracy).toInt()
        val isMoreAccurate = accDelta < 0
        val isSignificantlyLessAccurate = accDelta > 200
        val isNewer = timeDelta > 0

        return when {
            isMoreAccurate -> candidate
            isNewer && !isSignificantlyLessAccurate -> candidate
            else -> currentBest
        }
    }

    private fun isFreshAndAccurate(location: Location): Boolean {
        val ageMs = System.currentTimeMillis() - location.time
        val accOk = !location.hasAccuracy() || location.accuracy <= 100f
        return ageMs in 0..90_000 && accOk
    }

    private fun resolveAndRespond(location: Location, result: MethodChannel.Result) {
        fun respondWithAddresses(addresses: List<Address>?) {
            val first = addresses?.firstOrNull()
            val district = first?.subLocality?.trim() ?: ""
            val city = (first?.locality ?: first?.subAdminArea ?: "").trim()
            val adminArea = (first?.adminArea ?: "").trim()
            mainHandler.post {
                result.success(
                    mapOf(
                        "status" to "ok",
                        "latitude" to location.latitude,
                        "longitude" to location.longitude,
                        "accuracy" to (if (location.hasAccuracy()) location.accuracy.toDouble() else null),
                        "district" to district,
                        "city" to city,
                        "adminArea" to adminArea,
                    ),
                )
            }
        }

        if (!Geocoder.isPresent()) {
            respondWithAddresses(null)
            return
        }

        val geocoder = Geocoder(this, Locale("id", "ID"))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                geocoder.getFromLocation(location.latitude, location.longitude, 3) { addresses ->
                    respondWithAddresses(addresses)
                }
                return
            } catch (_: Exception) {
                // Fallback ke thread IO di bawah.
            }
        }

        ioExecutor.execute {
            val addresses = runCatching {
                @Suppress("DEPRECATION")
                geocoder.getFromLocation(location.latitude, location.longitude, 3)
            }.getOrNull()
            respondWithAddresses(addresses)
        }
    }

    override fun onDestroy() {
        runCatching {
            tts?.stop()
            tts?.shutdown()
        }
        tts = null
        ioExecutor.shutdownNow()
        super.onDestroy()
    }
}
