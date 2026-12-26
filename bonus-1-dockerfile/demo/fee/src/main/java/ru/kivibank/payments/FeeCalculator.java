package ru.kivibank.payments;

import java.math.BigDecimal;
import java.math.RoundingMode;

/** Transfer fee: 0.5% of the amount, at least 10.00, at most 500.00. */
public final class FeeCalculator {

    private static final BigDecimal RATE = new BigDecimal("0.005");
    private static final BigDecimal MIN = new BigDecimal("10.00");
    private static final BigDecimal MAX = new BigDecimal("500.00");

    private FeeCalculator() {
    }

    public static BigDecimal fee(BigDecimal amount) {
        if (amount.signum() <= 0) {
            throw new IllegalArgumentException("amount must be positive");
        }
        BigDecimal fee = amount.multiply(RATE).setScale(2, RoundingMode.HALF_UP);
        return fee.max(MIN).min(MAX);
    }
}
