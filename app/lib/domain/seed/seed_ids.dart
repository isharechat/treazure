/// 确定性种子 ID 与业务行 ID。纯 Dart（只依赖 `package:uuid`）。
library;

import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// 种子命名空间：固定常量，**永远不改**。改动会让所有设备生成另一套种子 ID。
const String kSeedNamespace = '6f1c2a3e-6b55-4c8e-9a51-6f2d9b0c7e11';

/// 默认账本 ID：按所有者生成，跨设备确定性。
///
/// 命名空间是 `ownerUserId`，因此同一用户的不同设备算出同一本默认账本。
String defaultBookId(String ownerUserId) =>
    _uuid.v5(kSeedNamespace, '$ownerUserId:book:default');

/// 账本内默认分类 ID：**命名空间是 `bookId`，不是 `userId`**。
///
/// [seedKey] 形如 `expense:food`。同一本账本的所有设备算出同一 ID，
/// 因此两台设备各自生成种子时内容一致，可按「种子冲突自动收敛」处理。
String seedCategoryId(String bookId, String seedKey) =>
    _uuid.v5(kSeedNamespace, '$bookId:category:$seedKey');

/// 新建业务行 / 批次 / 工单的 ID：UUIDv7（时间有序）。
String newUuidV7() => _uuid.v7();
