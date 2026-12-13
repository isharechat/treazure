package com.isharechat.treazure.server;

import static org.assertj.core.api.Assertions.assertThat;

import com.isharechat.treazure.server.util.Hashing;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;

class SnapshotManagementApiTest extends SyncApiTestBase {

    @Test
    void ownerCreatesSnapshotAndMembersCanDownloadIt() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens editor = register(uniqueUsername("edt"), "可编辑");
        UUID bookId = registerBook(owner, "账本");
        acceptInvite(editor, createInvite(owner, bookId));
        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));

        // 可编辑成员不能创建云端备份
        ResponseEntity<Map<String, Object>> denied = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, editor.accessToken(), 1);
        assertThat(denied.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(denied.getBody()).containsEntry("code", "FORBIDDEN_ROLE");

        ResponseEntity<Map<String, Object>> created = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        assertThat(created.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(created.getBody()).containsEntry("status", "READY")
                .containsEntry("trigger_type", "MANUAL");
        assertThat(created.getBody().get("row_counts")).isInstanceOf(Map.class);
        String snapshotId = (String) created.getBody().get("snapshot_id");

        // 列表对全体 ACTIVE 成员可见
        ResponseEntity<List<Map<String, Object>>> list = syncGetList(
                "/api/v1/books/" + bookId + "/sync/snapshots", editor.accessToken(), 1);
        assertThat(list.getBody()).hasSize(1);
        assertThat(list.getBody().get(0).get("row_counts")).isInstanceOf(Map.class);

        // 下载：文件流 + 校验和 + 格式版本
        ResponseEntity<byte[]> download = rest.exchange(
                "/api/v1/books/" + bookId + "/sync/snapshots/" + snapshotId + "/download",
                HttpMethod.GET, new HttpEntity<>(syncHeaders(editor.accessToken(), 1)), byte[].class);

        assertThat(download.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(download.getHeaders().getFirst("X-Format-Version")).isEqualTo("1");
        String checksum = download.getHeaders().getFirst("X-Checksum-Sha256");
        assertThat(checksum).isNotBlank();
        assertThat(HexFormat.of().formatHex(Hashing.digest("SHA-256", download.getBody())))
                .isEqualTo(checksum);
        // 下载返回服务端解密后的明文 JSON（不含服务端密钥依赖），可直接供客户端预览库解析
        String bodyText = new String(download.getBody(), java.nio.charset.StandardCharsets.UTF_8);
        assertThat(bodyText).contains("\"tables\"").contains(bookId.toString());
    }

    @Test
    void uploadedSnapshotMustMatchChecksumAndBeRestorable() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        UUID bookId = registerBook(owner, "账本");
        UUID accountId = UUID.randomUUID();
        push(owner, bookId, 1, UUID.randomUUID(),
                List.of(change("accounts", accountId, 0, accountFields("现金"))));

        ResponseEntity<Map<String, Object>> created = sync(HttpMethod.POST,
                "/api/v1/books/" + bookId + "/sync/snapshots", null, owner.accessToken(), 1);
        String snapshotId = (String) created.getBody().get("snapshot_id");
        ResponseEntity<byte[]> download = rest.exchange(
                "/api/v1/books/" + bookId + "/sync/snapshots/" + snapshotId + "/download",
                HttpMethod.GET, new HttpEntity<>(syncHeaders(owner.accessToken(), 1)), byte[].class);
        byte[] file = download.getBody();
        String checksum = HexFormat.of().formatHex(Hashing.digest("SHA-256", file));

        // 校验和不符 → 400
        HttpHeaders badHeaders = syncHeaders(owner.accessToken(), 1);
        badHeaders.setContentType(MediaType.APPLICATION_OCTET_STREAM);
        badHeaders.set("X-Checksum-Sha256", "0".repeat(64));
        ResponseEntity<Map<String, Object>> bad = rest.exchange(
                "/api/v1/books/" + bookId + "/sync/snapshots/upload", HttpMethod.POST,
                new HttpEntity<>(file, badHeaders),
                new org.springframework.core.ParameterizedTypeReference<Map<String, Object>>() {
                });
        assertThat(bad.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(bad.getBody()).containsEntry("code", "CHECKSUM_MISMATCH");

        HttpHeaders headers = syncHeaders(owner.accessToken(), 1);
        headers.setContentType(MediaType.APPLICATION_OCTET_STREAM);
        headers.set("X-Checksum-Sha256", checksum);
        ResponseEntity<Map<String, Object>> uploaded = rest.exchange(
                "/api/v1/books/" + bookId + "/sync/snapshots/upload", HttpMethod.POST,
                new HttpEntity<>(file, headers),
                new org.springframework.core.ParameterizedTypeReference<Map<String, Object>>() {
                });

        assertThat(uploaded.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(uploaded.getBody()).containsEntry("trigger_type", "CLIENT_UPLOAD")
                .containsEntry("status", "READY");
        assertThat(jdbc.queryForObject("SELECT count(*) FROM cloud_snapshots WHERE book_id = ? AND status = 'READY'",
                Integer.class, bookId)).isEqualTo(2);
    }

    @Test
    void snapshotListIsDeniedForNonMember() {
        Tokens owner = register(uniqueUsername("own"), "所有者");
        Tokens stranger = register(uniqueUsername("str"), "陌生人");
        UUID bookId = registerBook(owner, "账本");

        ResponseEntity<Map<String, Object>> resp = syncGet(
                "/api/v1/books/" + bookId + "/sync/snapshots", stranger.accessToken(), 1);

        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);
        assertThat(resp.getBody()).containsEntry("code", "NOT_A_MEMBER");
    }
}
