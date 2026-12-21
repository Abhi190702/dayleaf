package app.dayleaf.dayleaf

/** Main-thread admission and invalidation for the single native model. */
internal class ModelOperation {
    var active: String? = null
        private set
    var cancelled = false
        private set
    var closed = false
        private set

    fun begin(key: String): Boolean {
        if (active != null || key.isBlank() || closed) return false
        active = key
        cancelled = false
        return true
    }
    fun accepts(key: String) = !cancelled && !closed && active == key
    fun cancel(key: String? = null): Boolean {
        if (active == null || (key != null && key != active)) return false
        cancelled = true
        return true
    }
    fun finish(key: String) {
        if (active == key) active = null
    }
    fun close() {
        closed = true
        cancel()
    }
}
