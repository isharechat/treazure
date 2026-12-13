package com.isharechat.treazure.server.config;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * 服务端全部可调参数。敏感值一律来自环境变量，不写进仓库。
 */
@ConfigurationProperties(prefix = "treazure")
public class TreazureProperties {

    private final Jwt jwt = new Jwt();
    private final Sync sync = new Sync();
    private final Snapshot snapshot = new Snapshot();
    private final Ops ops = new Ops();
    private final Limits limits = new Limits();
    private final Invite invite = new Invite();

    public Jwt getJwt() { return jwt; }
    public Sync getSync() { return sync; }
    public Snapshot getSnapshot() { return snapshot; }
    public Ops getOps() { return ops; }
    public Limits getLimits() { return limits; }
    public Invite getInvite() { return invite; }

    public static class Jwt {
        /** HS256 密钥，至少 32 字节；来自环境变量 JWT_SECRET。 */
        private String secret;
        private String issuer = "treazure";
        private Duration accessTtl = Duration.ofMinutes(15);
        private Duration refreshTtl = Duration.ofDays(30);

        public String getSecret() { return secret; }
        public void setSecret(String secret) { this.secret = secret; }
        public String getIssuer() { return issuer; }
        public void setIssuer(String issuer) { this.issuer = issuer; }
        public Duration getAccessTtl() { return accessTtl; }
        public void setAccessTtl(Duration accessTtl) { this.accessTtl = accessTtl; }
        public Duration getRefreshTtl() { return refreshTtl; }
        public void setRefreshTtl(Duration refreshTtl) { this.refreshTtl = refreshTtl; }
    }

    public static class Sync {
        /** 服务端最低支持的 X-Sync-Protocol 版本，低于此值返回 426 CLIENT_TOO_OLD。 */
        private int minProtocolVersion = 1;
        /** 事务开头 SET LOCAL lock_timeout；超时返回 503 UNAVAILABLE + Retry-After。 */
        private Duration lockTimeout = Duration.ofSeconds(3);
        private int retryAfterSeconds = 2;
        /** 单批次上限：500 行 / 1 MB，超限返回 413 PAYLOAD_TOO_LARGE。 */
        private int maxBatchRows = 500;
        private long maxBatchBytes = 1024L * 1024L;
        private int pullDefaultLimit = 500;
        private int pullMaxLimit = 1000;
        private int snapshotDefaultLimit = 1000;
        private int snapshotMaxLimit = 5000;
        /** 还原阶段 3 的 CAS 冲突重试次数（回到阶段 2 重新取基线）。 */
        private int restoreMaxRetries = 2;
        /** 快照上传单文件上限。 */
        private long maxUploadBytes = 256L * 1024L * 1024L;

        public int getMinProtocolVersion() { return minProtocolVersion; }
        public void setMinProtocolVersion(int minProtocolVersion) { this.minProtocolVersion = minProtocolVersion; }
        public Duration getLockTimeout() { return lockTimeout; }
        public void setLockTimeout(Duration lockTimeout) { this.lockTimeout = lockTimeout; }
        public int getRetryAfterSeconds() { return retryAfterSeconds; }
        public void setRetryAfterSeconds(int retryAfterSeconds) { this.retryAfterSeconds = retryAfterSeconds; }
        public int getMaxBatchRows() { return maxBatchRows; }
        public void setMaxBatchRows(int maxBatchRows) { this.maxBatchRows = maxBatchRows; }
        public long getMaxBatchBytes() { return maxBatchBytes; }
        public void setMaxBatchBytes(long maxBatchBytes) { this.maxBatchBytes = maxBatchBytes; }
        public int getPullDefaultLimit() { return pullDefaultLimit; }
        public void setPullDefaultLimit(int pullDefaultLimit) { this.pullDefaultLimit = pullDefaultLimit; }
        public int getPullMaxLimit() { return pullMaxLimit; }
        public void setPullMaxLimit(int pullMaxLimit) { this.pullMaxLimit = pullMaxLimit; }
        public int getSnapshotDefaultLimit() { return snapshotDefaultLimit; }
        public void setSnapshotDefaultLimit(int snapshotDefaultLimit) { this.snapshotDefaultLimit = snapshotDefaultLimit; }
        public int getSnapshotMaxLimit() { return snapshotMaxLimit; }
        public void setSnapshotMaxLimit(int snapshotMaxLimit) { this.snapshotMaxLimit = snapshotMaxLimit; }
        public int getRestoreMaxRetries() { return restoreMaxRetries; }
        public void setRestoreMaxRetries(int restoreMaxRetries) { this.restoreMaxRetries = restoreMaxRetries; }
        public long getMaxUploadBytes() { return maxUploadBytes; }
        public void setMaxUploadBytes(long maxUploadBytes) { this.maxUploadBytes = maxUploadBytes; }
    }

    public static class Snapshot {
        /** 本地快照根目录（Docker volume 挂载点）。 */
        private String dir = "/var/lib/treazure/snapshots";
        /** AES-256-GCM 密钥，Base64 编码的 32 字节；来自环境变量 SNAPSHOT_ENCRYPTION_KEY。 */
        private String encryptionKey;
        private int formatVersion = 1;

        public String getDir() { return dir; }
        public void setDir(String dir) { this.dir = dir; }
        public String getEncryptionKey() { return encryptionKey; }
        public void setEncryptionKey(String encryptionKey) { this.encryptionKey = encryptionKey; }
        public int getFormatVersion() { return formatVersion; }
        public void setFormatVersion(int formatVersion) { this.formatVersion = formatVersion; }
    }

    public static class Ops {
        /** 运维任务总开关；默认关闭，部署时显式打开。 */
        private boolean enabled = false;
        private Duration batchRetention = Duration.ofDays(7);
        private Duration tombstoneRetention = Duration.ofDays(90);
        private Duration metadataRetention = Duration.ofDays(90);
        private Duration autoDailyRetention = Duration.ofDays(30);
        private Duration guardRetention = Duration.ofDays(90);
        private Duration clientUploadRetention = Duration.ofDays(30);
        private int manualKeep = 20;

        public boolean isEnabled() { return enabled; }
        public void setEnabled(boolean enabled) { this.enabled = enabled; }
        public Duration getBatchRetention() { return batchRetention; }
        public void setBatchRetention(Duration batchRetention) { this.batchRetention = batchRetention; }
        public Duration getTombstoneRetention() { return tombstoneRetention; }
        public void setTombstoneRetention(Duration tombstoneRetention) { this.tombstoneRetention = tombstoneRetention; }
        public Duration getMetadataRetention() { return metadataRetention; }
        public void setMetadataRetention(Duration metadataRetention) { this.metadataRetention = metadataRetention; }
        public Duration getAutoDailyRetention() { return autoDailyRetention; }
        public void setAutoDailyRetention(Duration autoDailyRetention) { this.autoDailyRetention = autoDailyRetention; }
        public Duration getGuardRetention() { return guardRetention; }
        public void setGuardRetention(Duration guardRetention) { this.guardRetention = guardRetention; }
        public Duration getClientUploadRetention() { return clientUploadRetention; }
        public void setClientUploadRetention(Duration clientUploadRetention) { this.clientUploadRetention = clientUploadRetention; }
        public int getManualKeep() { return manualKeep; }
        public void setManualKeep(int manualKeep) { this.manualKeep = manualKeep; }
    }

    public static class Limits {
        private int maxBooksPerUser = 50;
        private int maxMembersPerBook = 10;

        public int getMaxBooksPerUser() { return maxBooksPerUser; }
        public void setMaxBooksPerUser(int maxBooksPerUser) { this.maxBooksPerUser = maxBooksPerUser; }
        public int getMaxMembersPerBook() { return maxMembersPerBook; }
        public void setMaxMembersPerBook(int maxMembersPerBook) { this.maxMembersPerBook = maxMembersPerBook; }
    }

    public static class Invite {
        private int codeLength = 8;
        private Duration ttl = Duration.ofDays(7);
        private int maxUses = 1;
        /** 邀请码哈希用的 HMAC 密钥；默认复用 JWT_SECRET。 */
        private String pepper;

        public int getCodeLength() { return codeLength; }
        public void setCodeLength(int codeLength) { this.codeLength = codeLength; }
        public Duration getTtl() { return ttl; }
        public void setTtl(Duration ttl) { this.ttl = ttl; }
        public int getMaxUses() { return maxUses; }
        public void setMaxUses(int maxUses) { this.maxUses = maxUses; }
        public String getPepper() { return pepper; }
        public void setPepper(String pepper) { this.pepper = pepper; }
    }
}
