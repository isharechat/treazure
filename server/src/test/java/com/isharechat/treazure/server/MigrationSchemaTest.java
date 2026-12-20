package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;

/** 迁移在空库跑通，且 DDL 与 01-server-schema.md 逐表一致的关键点。 */
@SpringBootTest
class MigrationSchemaTest extends AbstractIntegrationTest {

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void allTablesCreated() {
        List<String> tables = jdbc.queryForList(
                "SELECT table_name FROM information_schema.tables WHERE table_schema = 'public'", String.class);
        assertThat(tables).contains(
                "users", "refresh_tokens",
                "book_sync_state", "sync_push_batches", "books", "accounts", "categories", "transactions",
                "cloud_snapshots", "sync_restore_logs",
                "book_members", "book_member_events", "book_invites", "book_transfer_requests",
                "sync_conflicts", "book_events");
    }

    @Test
    void tenantColumnIsBookIdNotUserId() {
        List<String> columns = jdbc.queryForList(
                "SELECT column_name FROM information_schema.columns WHERE table_name = 'transactions'", String.class);
        assertThat(columns).contains("book_id", "created_by", "updated_by", "to_amount", "metadata");
        assertThat(columns).doesNotContain("user_id");
    }

    @Test
    void booksHasNoIsDefaultColumn() {
        List<String> columns = jdbc.queryForList(
                "SELECT column_name FROM information_schema.columns WHERE table_name = 'books'", String.class);
        assertThat(columns).doesNotContain("is_default");
    }

    @Test
    void keyIndexesExist() {
        List<String> indexes = jdbc.queryForList(
                "SELECT indexname FROM pg_indexes WHERE schemaname = 'public'", String.class);
        assertThat(indexes).contains(
                "uq_book_single_owner", "uq_book_invite_live", "uq_btr_pending",
                "idx_accounts_pull", "idx_categories_pull", "idx_tx_pull",
                "idx_sc_changed", "idx_sc_open", "idx_book_members_user", "idx_tx_impact");
    }

    @Test
    void businessForeignKeysAreDeferrable() {
        List<String> deferrable = jdbc.queryForList("""
                SELECT conname FROM pg_constraint
                WHERE contype = 'f' AND condeferrable AND condeferred
                """, String.class);
        assertThat(deferrable).contains(
                "fk_accounts_book", "fk_categories_book", "fk_categories_parent",
                "fk_tx_book", "fk_tx_account", "fk_tx_to_account", "fk_tx_category");
    }

    @Test
    void amountAndShapeChecksExist() {
        List<String> checks = jdbc.queryForList("""
                SELECT conname FROM pg_constraint WHERE contype = 'c' AND conrelid = 'transactions'::regclass
                """, String.class);
        assertThat(checks).contains("chk_tx_amount", "chk_tx_shape", "chk_tx_type", "chk_tx_metadata");
    }

    @Test
    void flywayRecordedAllMigrations() {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT version, success FROM flyway_schema_history ORDER BY installed_rank");
        assertThat(rows).hasSize(3);
        assertThat(rows).allSatisfy(row -> assertThat(row.get("success")).isEqualTo(true));
        Set<String> versions = Set.of(String.valueOf(rows.get(0).get("version")), String.valueOf(rows.get(1).get("version")), String.valueOf(rows.get(2).get("version")));
        assertThat(versions).containsExactlyInAnyOrder("1", "2", "3");
    }

    @Test
    void v3CreditFieldsAndAvatarKeyPresent() {
        List<String> accountCols = jdbc.queryForList(
                "SELECT column_name FROM information_schema.columns WHERE table_name = 'accounts'", String.class);
        assertThat(accountCols).contains("credit_limit", "repayment_day");
        List<String> accountChecks = jdbc.queryForList("""
                SELECT conname FROM pg_constraint WHERE contype = 'c' AND conrelid = 'accounts'::regclass
                """, String.class);
        assertThat(accountChecks).contains("chk_accounts_credit_limit", "chk_accounts_repayment_day");
        List<String> userCols = jdbc.queryForList(
                "SELECT column_name FROM information_schema.columns WHERE table_name = 'users'", String.class);
        assertThat(userCols).contains("avatar_key");
    }
}
