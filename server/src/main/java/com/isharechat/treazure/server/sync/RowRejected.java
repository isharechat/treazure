package com.isharechat.treazure.server.sync;

/** 逐行拒绝（毒丸）：只影响该行，其余行照常处理（02 §3）。 */
public class RowRejected extends RuntimeException {

    private final String reason;
    private final String detail;

    public RowRejected(String reason, String detail) {
        super(reason + ": " + detail);
        this.reason = reason;
        this.detail = detail;
    }

    public static RowRejected validation(String detail) {
        return new RowRejected("VALIDATION_FAILED", detail);
    }

    public static RowRejected missingParent(String detail) {
        return new RowRejected("MISSING_PARENT", detail);
    }

    public String reason() {
        return reason;
    }

    public String detail() {
        return detail;
    }
}
