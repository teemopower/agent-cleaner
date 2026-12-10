package com.adaptationapps.agentcleaner.engine

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OvationTest {
    private val day = 24L * 60 * 60 * 1000
    private val now = 1_800_000_000_000L

    @Test fun firstSmallCleanupWaits() = assertFalse(Ovation.due(1, 20_000_000, null, 0, "1.0.1", now))
    @Test fun bigFirstCleanupAsks() = assertTrue(Ovation.due(1, 200_000_000, null, 0, "1.0.1", now))
    @Test fun secondCleanupAsks() = assertTrue(Ovation.due(2, 1_000, null, 0, "1.0.1", now))
    @Test fun sameVersionNeverAgain() = assertFalse(Ovation.due(9, 900_000_000, "1.0.1", now - 30 * day, "1.0.1", now))
    @Test fun newVersionWaitsFourDays() {
        assertFalse(Ovation.due(9, 900_000_000, "1.0.0", now - 3 * day, "1.0.1", now))
        assertTrue(Ovation.due(9, 900_000_000, "1.0.0", now - 5 * day, "1.0.1", now))
    }
}
