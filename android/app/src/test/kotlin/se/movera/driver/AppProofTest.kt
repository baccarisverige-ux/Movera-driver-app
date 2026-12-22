package se.movera.driver

import org.junit.Assert.assertEquals
import org.junit.Test

/** Job 33: which of Google's errors a later try can help. The numbers are from Google's page. */
class AppProofTest {
    @Test
    fun onlyPassingTroubleIsTriedAgain() {
        for (code in listOf(-3, -8, -12, -17, -100)) assertEquals("$code", "again", AppProof.word(code))
        for (code in listOf(-1, -2, -4, -5, -6, -7, -9, -10, -11, -13, -14, -15, -16, 0, null)) {
            assertEquals("$code", "no", AppProof.word(code))
        }
    }
}
