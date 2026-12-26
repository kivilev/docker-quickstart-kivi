package ru.kivibank.payments;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class FeeCalculatorTest {

    @Test
    void halfPercent() {
        assertEquals(new BigDecimal("7.50").max(new BigDecimal("10.00")), FeeCalculator.fee(new BigDecimal("1500.00")));
        assertEquals(new BigDecimal("50.00"), FeeCalculator.fee(new BigDecimal("10000.00")));
    }

    @Test
    void minimumAndMaximum() {
        assertEquals(new BigDecimal("10.00"), FeeCalculator.fee(new BigDecimal("100.00")));
        assertEquals(new BigDecimal("500.00"), FeeCalculator.fee(new BigDecimal("1000000.00")));
    }

    @Test
    void rejectsNonPositive() {
        assertThrows(IllegalArgumentException.class, () -> FeeCalculator.fee(BigDecimal.ZERO));
    }
}
