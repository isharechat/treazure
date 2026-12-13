package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

/**
 * 同步接口 Header 约定（02 §1）：X-Device-Id / X-Sync-Protocol / X-Sync-Epoch。
 * 只挂在 /api/v1/books/{book_id}/sync/** 上；成员与账本接口不需要这些头。
 * 解析结果放进 request attribute，供同步接口直接取用。
 */
@Component
public class SyncHeaderInterceptor implements HandlerInterceptor {

    public static final String ATTR_DEVICE_ID = "treazure.sync.deviceId";
    public static final String ATTR_PROTOCOL = "treazure.sync.protocol";
    public static final String ATTR_EPOCH = "treazure.sync.epoch";

    private final TreazureProperties props;
    private final SyncMetrics metrics;

    public SyncHeaderInterceptor(TreazureProperties props, SyncMetrics metrics) {
        this.props = props;
        this.metrics = metrics;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        String deviceId = request.getHeader("X-Device-Id");
        if (deviceId == null || deviceId.isBlank()) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "MISSING_HEADER", "缺少 X-Device-Id");
        }
        if (deviceId.length() > 64) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "X-Device-Id 超过 64 字符");
        }

        String protocolHeader = request.getHeader("X-Sync-Protocol");
        if (protocolHeader == null || protocolHeader.isBlank()) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "MISSING_HEADER", "缺少 X-Sync-Protocol");
        }
        int protocol;
        try {
            protocol = Integer.parseInt(protocolHeader.trim());
        } catch (NumberFormatException e) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "X-Sync-Protocol 必须是整数");
        }
        if (protocol < props.getSync().getMinProtocolVersion()) {
            metrics.clientTooOld(bookIdOf(request.getRequestURI()), protocol, props.getSync().getMinProtocolVersion());
            throw ApiException.of(HttpStatus.UPGRADE_REQUIRED, "CLIENT_TOO_OLD",
                    "同步协议版本过低，请升级客户端")
                    .with("min_protocol_version", props.getSync().getMinProtocolVersion());
        }

        // /sync/state 与 /sync/restore 不校验纪元
        String path = request.getRequestURI();
        boolean epochExempt = path.endsWith("/sync/state") || path.endsWith("/sync/restore");
        if (!epochExempt) {
            String epochHeader = request.getHeader("X-Sync-Epoch");
            if (epochHeader == null || epochHeader.isBlank()) {
                throw ApiException.of(HttpStatus.BAD_REQUEST, "MISSING_HEADER", "缺少 X-Sync-Epoch");
            }
            try {
                request.setAttribute(ATTR_EPOCH, Integer.parseInt(epochHeader.trim()));
            } catch (NumberFormatException e) {
                throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "X-Sync-Epoch 必须是整数");
            }
        }

        request.setAttribute(ATTR_DEVICE_ID, deviceId);
        request.setAttribute(ATTR_PROTOCOL, protocol);
        return true;
    }

    /** 从 /api/v1/books/{book_id}/sync/** 里取出 book_id，仅用于按账本计数。 */
    static UUID bookIdOf(String path) {
        String[] parts = path.split("/");
        for (int i = 0; i < parts.length - 1; i++) {
            if ("books".equals(parts[i])) {
                try {
                    return UUID.fromString(parts[i + 1]);
                } catch (IllegalArgumentException e) {
                    return null;
                }
            }
        }
        return null;
    }
}
