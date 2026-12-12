package com.isharechat.treazure.server.common;

import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.http.HttpStatus;

/**
 * 统一错误体：{ "code": "...", "message": "...", ...扩展字段 }。
 * 403（权限）与 409（冲突 / 纪元）必须走不同 code，客户端据此走不同通道。
 */
public class ApiException extends RuntimeException {

    private final HttpStatus status;
    private final String code;
    private final Map<String, Object> details = new LinkedHashMap<>();

    public ApiException(HttpStatus status, String code, String message) {
        super(message);
        this.status = status;
        this.code = code;
    }

    public static ApiException of(HttpStatus status, String code, String message) {
        return new ApiException(status, code, message);
    }

    public ApiException with(String key, Object value) {
        details.put(key, value);
        return this;
    }

    public HttpStatus status() { return status; }
    public String code() { return code; }
    public Map<String, Object> details() { return details; }

    public Map<String, Object> body() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("code", code);
        body.put("message", getMessage());
        body.putAll(details);
        return body;
    }
}
