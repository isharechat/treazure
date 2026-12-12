package com.isharechat.treazure.server;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Base64;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * 集成测试基类：每个 JVM 起一个 PostgreSQL 容器，Flyway 在空库上跑正向迁移。
 * 密钥全部是测试专用值，不进仓库。
 */
public abstract class AbstractIntegrationTest {

    protected static final String TEST_JWT_SECRET = "test-secret-key-with-at-least-32-bytes!!";
    protected static final String TEST_SNAPSHOT_KEY =
            Base64.getEncoder().encodeToString(new byte[32]).replace("A", "B");
    protected static final Path SNAPSHOT_DIR = createTempDir();

    protected static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:17")
            .withDatabaseName("treazure")
            .withUsername("treazure")
            .withPassword("treazure-test");

    static {
        POSTGRES.start();
    }

    @DynamicPropertySource
    static void registerProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", POSTGRES::getJdbcUrl);
        registry.add("spring.datasource.username", POSTGRES::getUsername);
        registry.add("spring.datasource.password", POSTGRES::getPassword);
        registry.add("treazure.jwt.secret", () -> TEST_JWT_SECRET);
        registry.add("treazure.snapshot.dir", () -> SNAPSHOT_DIR.toString());
        registry.add("treazure.snapshot.encryption-key", () -> TEST_SNAPSHOT_KEY);
    }

    private static Path createTempDir() {
        try {
            return Files.createTempDirectory("treazure-snapshots-test");
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
