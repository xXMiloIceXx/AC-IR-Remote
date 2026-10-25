package com.xxjsxx.panasonic.panasonic_ir_remote

import android.content.Context
import android.hardware.ConsumerIrManager
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.xxjsxx.panasonic/ir"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val irManager = getSystemService(Context.CONSUMER_IR_SERVICE) as? ConsumerIrManager

            when (call.method) {
                "hasIrEmitter" -> {
                    result.success(irManager?.hasIrEmitter() ?: false)
                }
                "transmitPronto" -> {
                    val pronto = call.argument<String>("code")
                    if (pronto.isNullOrBlank()) {
                        result.error("INVALID_CODE", "Pronto hex code is empty", null)
                        return@setMethodCallHandler
                    }
                    if (irManager == null || !irManager.hasIrEmitter()) {
                        result.error("NO_IR_EMITTER", "Device does not have a Consumer IR emitter", null)
                        return@setMethodCallHandler
                    }

                    try {
                        val tokens = pronto.trim().split("\\s+".toRegex()).toMutableList()
                        if (tokens.size < 4) {
                            result.error("INVALID_FORMAT", "Pronto code too short", null)
                            return@setMethodCallHandler
                        }

                        // Pronto format:
                        // token 0: format (0000 = learned raw)
                        // token 1: carrier frequency divisor (e.g. 0073, 006D)
                        // token 2: burst pair count 1
                        // token 3: burst pair count 2
                        tokens.removeAt(0)
                        val freqDivisor = tokens.removeAt(0).toInt(16)
                        tokens.removeAt(0)
                        tokens.removeAt(0)

                        // Carrier frequency in Hz: 1,000,000 / (freqDivisor * 0.241246)
                        val freq = (1000000.0 / (freqDivisor * 0.241246)).toInt()
                        val periodUs = 1000000 / freq

                        val pattern = IntArray(tokens.size) { i ->
                            tokens[i].toInt(16) * periodUs
                        }

                        irManager.transmit(freq, pattern)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("TRANSMIT_FAILED", e.message, null)
                    }
                }
                "transmitRaw" -> {
                    val freq = call.argument<Int>("frequency") ?: 38000
                    if (irManager == null || !irManager.hasIrEmitter()) {
                        result.error("NO_IR_EMITTER", "Device does not have a Consumer IR emitter", null)
                        return@setMethodCallHandler
                    }

                    try {
                        val pattern: IntArray = when {
                            call.hasArgument("pattern") && call.argument<List<Int>>("pattern") != null -> {
                                val list = call.argument<List<Int>>("pattern")!!
                                IntArray(list.size) { list[it] }
                            }
                            call.hasArgument("mainframe") && !call.argument<String>("mainframe").isNullOrBlank() -> {
                                val mf = call.argument<String>("mainframe")!!
                                val parts = mf.split(",")
                                IntArray(parts.size) { parts[it].trim().toInt() }
                            }
                            else -> {
                                result.error("INVALID_ARGS", "Missing pattern or mainframe", null)
                                return@setMethodCallHandler
                            }
                        }

                        irManager.transmit(freq, pattern)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("TRANSMIT_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
