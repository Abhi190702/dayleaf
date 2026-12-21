package app.dayleaf.dayleaf

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import kotlinx.coroutines.*
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection

internal object QwenFile {
    const val size = 977184032L
    const val sha = "2a72330b504a6596d53a2c00923c57173b10f1b83e6a541213ffec08d1fc5de8"
    const val url = "https://huggingface.co/litert-community/Qwen3-1.7B/resolve/87603f0ff3fe74b9b77ed0477edb773b4b596f32/Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm"
    const val headroom = 1120000000L
    fun allowed(url: URL): Boolean {
        val host = url.host.lowercase()
        return url.protocol == "https" && url.userInfo == null &&
            (url.port == -1 || url.port == 443) &&
            (host == "huggingface.co" || host.endsWith(".huggingface.co") || host.endsWith(".hf.co"))
    }

    fun rangeOk(code: Int, range: String?, start: Long, previous: String?, tag: String?): Boolean {
        return code == 206 && start in 1 until size && !previous.isNullOrBlank() &&
            !previous.startsWith("W/") && previous == tag &&
            range == "bytes $start-${size - 1}/$size"
    }

    suspend fun valid(f: File): Boolean {
        if (f.length() != size) return false
        val digest = MessageDigest.getInstance("SHA-256")
        val bytes = ByteArray(256 * 1024)
        f.inputStream().use { input ->
            while (true) {
                currentCoroutineContext().ensureActive()
                val n = input.read(bytes)
                if (n < 0) break
                digest.update(bytes, 0, n)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) } == sha
    }
}

/** One immutable version. A partial file never replaces the active file. */
internal class ModelDepot(private val context: Context) {
    private val dir = File(context.noBackupFilesDir, "qwen-v1").apply { mkdirs() }
    val model = File(dir, "Qwen3-1.7B_dynamic_wi4b32_afp32.litertlm")
    private val partial = File(dir, "qwen.part")
    private val tagFile = File(dir, "object-id")
    private val imported = File(dir, "import.part")
    @Volatile var state = if (model.exists()) "installed" else if (partial.exists()) "paused" else "missing"
    @Volatile var error: String? = null
    @Volatile var count = if (model.exists()) model.length() else partial.length()
    @Volatile var verified = false
    val available get() = dir.usableSpace
    val required get() = QwenFile.size - partial.length().coerceAtMost(QwenFile.size) + QwenFile.headroom
    init { imported.delete() }

    fun discard() {
        partial.delete()
        tagFile.delete()
        imported.delete()
        count = if (model.exists()) model.length() else 0
        state = if (model.exists()) "installed" else "missing"
        error = null
    }

    fun remove() {
        discard()
        check(!model.exists() || model.delete())
        verified = false
        count = 0
        state = "removed"
    }

    private fun wifi() {
        val manager = context.getSystemService(ConnectivityManager::class.java)
        check(manager.getNetworkCapabilities(manager.activeNetwork)
            ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true) { "wifi" }
    }

    private suspend fun stage(input: InputStream, file: File, offset: Long, onlyWifi: Boolean) {
        check(available >= QwenFile.size - offset + QwenFile.headroom) { "storage" }
        count = offset
        val buffer = ByteArray(256 * 1024)
        var nextCheck = count
        FileOutputStream(file, offset > 0).use { output ->
            while (true) {
                currentCoroutineContext().ensureActive()
                if (count >= nextCheck) {
                    if (onlyWifi) wifi()
                    check(available > 32_000_000L) { "storage" }
                    nextCheck = count + 4_000_000L
                }
                val n = input.read(buffer)
                if (n == -1) break
                check(count + n <= QwenFile.size) { "integrity" }
                output.write(buffer, 0, n)
                count += n
            }
            output.fd.sync()
        }
        check(count == QwenFile.size) { "incomplete" }
    }

    suspend fun verify(f: File = model) {
        state = "verifying"
        if (!QwenFile.valid(f)) {
            if (f != model) f.delete() else verified = false
            error("integrity")
        }
        currentCoroutineContext().ensureActive()
        if (f != model) check(f.renameTo(model)) { "storage" }
        verified = true
        discard()
    }

    suspend fun install(uri: Uri?, onlyWifi: Boolean) {
        error = null
        state = if (uri == null) "downloading" else "importing"
        try {
            if (uri != null) {
                require(uri.scheme == "content")
                context.contentResolver.openInputStream(uri)!!.use { stage(it, imported, 0, false) }
                verify(imported)
            } else {
                if (onlyWifi) wifi()
                if (partial.length() != QwenFile.size) download(onlyWifi)
                verify(partial)
            }
        } finally {
            imported.delete()
        }
    }

    private suspend fun download(onlyWifi: Boolean) {
        var start = partial.length()
        val previous = if (tagFile.exists()) tagFile.readText() else null
        if (previous.isNullOrBlank() || previous.startsWith("W/") || start >= QwenFile.size) start = 0
        var url = URL(QwenFile.url)
        repeat(9) {
            currentCoroutineContext().ensureActive()
            require(QwenFile.allowed(url))
            val c = url.openConnection() as HttpsURLConnection
            try {
                c.instanceFollowRedirects = false
                c.connectTimeout = 25000
                c.readTimeout = 30000
                c.setRequestProperty("Accept-Encoding", "identity")
                if (start > 0) {
                    c.setRequestProperty("Range", "bytes=$start-")
                    c.setRequestProperty("If-Range", previous!!)
                }
                val code = c.responseCode
                if (code in listOf(301, 302, 303, 307, 308)) {
                    url = URL(url, c.getHeaderField("Location"))
                    return@repeat
                }
                val tag = c.getHeaderField("ETag")
                if (code == 200) {
                    start = 0
                    require(c.contentLengthLong == -1L || c.contentLengthLong == QwenFile.size) { "integrity" }
                    partial.delete()
                    tagFile.writeText(tag ?: "")
                } else if (!QwenFile.rangeOk(code, c.getHeaderField("Content-Range"), start, previous, tag)) {
                    if (start == 0L) error("network")
                    start = 0
                    url = URL(QwenFile.url)
                    return@repeat
                }
                c.inputStream.use { input -> stage(input, partial, start, onlyWifi) }
                return
            } finally { c.disconnect() }
        }
        error("network")
    }
}
