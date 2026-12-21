package app.dayleaf.dayleaf

import org.junit.Test
import org.junit.Assert.*

class ModelOperationTest {
    @Test fun cancellationInvalidatesCallbacksUntilReaped() {
        val op = ModelOperation()
        assertTrue(op.begin("first"))
        assertTrue(op.accepts("first"))
        assertFalse(op.begin("second"))
        assertFalse(op.cancel("other"))
        assertTrue(op.cancel("first"))
        assertFalse(op.accepts("first"))
        assertFalse(op.begin("second"))
        op.finish("first")
        assertTrue(op.begin("second"))
        op.finish("first")
        assertFalse(op.accepts("first"))
        assertTrue(op.accepts("second"))
    }
    @Test fun closeInvalidatesCallbacksAndBlocksRestart() {
        val op = ModelOperation()
        assertTrue(op.begin("transfer"))
        op.close()
        assertFalse(op.accepts("transfer"))
        op.finish("transfer")
        assertFalse(op.begin("retry"))
    }
    @Test fun retryAfterFailedLoad() {
        val op = ModelOperation()
        assertFalse(op.cancel())
        assertTrue(op.begin("load"))
        op.finish("load")
        assertTrue(op.begin("load"))
        assertTrue(op.accepts("load"))
    }
}
