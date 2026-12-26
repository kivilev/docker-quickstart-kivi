package ru.kivibank.payments;

import java.math.BigDecimal;

/** Kivi Bank (fictional bank): payment fee calculator, training project of the course Docker: Quick start. */
public final class App {

    private App() {
    }

    public static void main(String[] args) {
        BigDecimal amount = args.length > 0 ? new BigDecimal(args[0]) : new BigDecimal("1500.00");
        System.out.println("kivi-payments 1.0: fee for " + amount + " is " + FeeCalculator.fee(amount));
    }
}
