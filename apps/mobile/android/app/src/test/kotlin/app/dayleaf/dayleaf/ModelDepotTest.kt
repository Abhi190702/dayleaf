package app.dayleaf.dayleaf

import kotlinx.coroutines.runBlocking
import org.junit.Assert.*
import org.junit.Test
import java.io.File
import java.net.URL

class ModelDepotTest {
    @Test fun trustedTransferOnly() {
        assertTrue(QwenFile.allowed(URL(QwenFile.url)))
        assertTrue(QwenFile.allowed(URL("https://cas-bridge.xethub.hf.co/file")))
        for (url in listOf("https://hf.co.example.org/", "http://huggingface.co/", "https://a@huggingface.co/", "https://huggingface.co:80/")) {
            assertFalse(QwenFile.allowed(URL(url)))
        }
    }
    @Test fun resumeRequiresExactContentAndIdentity() {
        val range = "bytes 99-977184031/977184032"
        assertTrue(QwenFile.rangeOk(206, range, 99L, "a", "a"))
        assertFalse(QwenFile.rangeOk(206, range, 10L, "a", "a"))
        assertFalse(QwenFile.rangeOk(206, range, 99L, "a", "b"))
        assertFalse(QwenFile.rangeOk(200, range, 99L, "a", "a"))
        assertFalse(QwenFile.rangeOk(206, range, 99L, "W/a", "W/a"))
    }
    @Test fun rejectIncomplete() {
        val temp = File.createTempFile("qwen", ".bin")
        try {
            temp.writeText("invalid")
            assertFalse(runBlocking { QwenFile.valid(temp) })
        } finally { temp.delete() }
    }
}
