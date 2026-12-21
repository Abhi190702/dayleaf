package app.dayleaf.dayleaf

import android.app.ActivityManager
import android.content.Context
import android.net.Uri
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

internal class QwenBridge(private val app: Context, messenger: BinaryMessenger, private val pick: () -> Unit) {
    private val channel = MethodChannel(messenger, "dayleaf/qwen")
    private val depot = ModelDepot(app)
    private val engine = QwenEngine(app, depot)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val mutex = Mutex()
    private var request: String? = null
    private var job: Job? = null
    private var idle: Job? = null
    private var selecting = false
    private val operation = ModelOperation()
    private val closed get() = operation.closed
    private val abi get() = Build.SUPPORTED_ABIS.first()
    private val supported get() = abi in setOf("arm64-v8a", "x86_64")
    init { channel.setMethodCallHandler(::handle) }

    private fun status(): Map<String, Any?> {
        val m = ActivityManager.MemoryInfo()
        app.getSystemService(ActivityManager::class.java).getMemoryInfo(m)
        return mapOf("state" to (if (supported) depot.state else "unsupported"),
            "abi" to abi, "memory" to m.totalMem, "pressure" to m.lowMemory,
            "free" to depot.available, "required" to depot.required,
            "bytes" to depot.count,"installed" to depot.model.isFile, "error" to depot.error,
            "backend" to engine.backend, "metrics" to engine.last, "active" to (job != null))
    }

    fun picked(uri: Uri?) {
        if (!selecting) return
        selecting = false
        if (uri != null && !closed && job == null) start("import", null) {
            engine.release()
            depot.install(uri,false)
        }
    }
    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        when(call.method) {
            "status" -> return result.success(status())
            "cancel", "pause" -> {
                if (id == null || id == request) cancel()
                return result.success(null)
            }
            "release" -> { release(); return result.success(null) }
        }
        if (!supported || closed) return result.error("unsupported","Unavailable",null)
        if (job != null || selecting) return result.error("busy","Busy",null)
        when(call.method) {
            "import" -> {
                try { selecting = true; pick(); result.success(null) }
                catch (_:Exception) { selecting = false; result.error("picker","Unavailable",null) }
            }
            "download" -> {
                val wifi = call.argument<Boolean>("wifi") ?: true
                start("transfer", null) { engine.release(); depot.install(null, wifi) }
                result.success(null)
            }
            "remove", "discard", "verify", "load" -> {
                start(call.method, result) {
                    when(call.method) {
                        "remove" -> { engine.clearCache(); depot.remove() }
                        "discard" -> depot.discard()
                        "verify" -> { engine.release(); depot.verify() }
                        else -> engine.load()
                    }
                }
            }
            "generate" -> {
                if (id.isNullOrBlank()) return result.error("request","Missing request",null)
                val question = call.argument<String>("question").orEmpty()
                val facts = call.argument<String>("facts").orEmpty()
                val history = call.argument<List<Map<String,String>>>("history").orEmpty()
                request = id
                start(id, result) {
                    engine.generate(question, facts, history) { text ->
                        withContext(Dispatchers.Main) {
                            if (id == request && operation.accepts(id)) channel.invokeMethod("delta",mapOf("id" to id,"text" to text))
                        }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun start(key: String, result: MethodChannel.Result?, work: suspend () -> Unit) {
        if (!operation.begin(key)) {
            result?.error("busy", "Busy", null)
            return
        }
        idle?.cancel()
        depot.error = null
        job = scope.launch(start = CoroutineStart.LAZY) {
            var failure: String? = null
            try {
                withContext(Dispatchers.IO) { mutex.withLock { work() } }
            } catch (_: CancellationException) {
                failure = "cancelled"
                depot.state = if (key == "transfer") "paused" else if(depot.model.exists()) "installed" else "missing"
            } catch (e: Throwable) {
                failure = e.message?.takeIf { it in listOf("wifi","storage","integrity","length","missing","empty","memory","previous","incomplete","format") } ?: "failed"
                depot.error = failure
                depot.state = "failed"
            } finally {
                request = null
                if (failure != null) withContext(NonCancellable) {
                    withContext(Dispatchers.IO) { mutex.withLock { engine.release() } }
                }
                if (operation.cancelled) failure = "cancelled"
                operation.finish(key)
                job = null
                if (!closed) {
                    if (failure == null) result?.success(status()) else result?.error(failure, "Qwen stopped",null)
                    idle = scope.launch { delay(120000); if (job == null) release() }
                }
            }
        }
        job!!.start()
    }

    private fun cancel() {
        request = null
        operation.cancel()
        job?.cancel()
        engine.interrupt()
    }
    fun release() {
        idle?.cancel()
        if (request != null || depot.state in setOf("loading","busy")) cancel()
        scope.launch(Dispatchers.IO) { mutex.withLock { engine.release() } }
    }
    fun close() {
        operation.close()
        channel.setMethodCallHandler(null)
        cancel()
        idle?.cancel()
        scope.launch(Dispatchers.IO) {
            mutex.withLock { engine.release() }
            scope.cancel()
        }
    }
}
