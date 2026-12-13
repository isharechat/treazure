// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // The following template shows how to write tests ensuring your migrations
  // preserve existing data.
  // Testing this can be useful for migrations that change existing columns
  // (e.g. by alterating their type or constraints). Migrations that only add
  // tables or columns typically don't need these advanced tests. For more
  // information, see https://drift.simonbinder.eu/migrations/tests/#verifying-data-integrity
  // TODO: This generated template shows how these tests could be written. Adopt
  // it to your own needs when testing migrations with data integrity.
  test('migration from v1 to v2 does not corrupt data', () async {
    // Add data to insert into the old database, and the expected rows after the
    // migration.
    // TODO: Fill these lists
    final oldSyncStatesData = <v1.SyncStatesData>[];
    final expectedNewSyncStatesData = <v2.SyncStatesData>[];

    final oldSyncOutboxData = <v1.SyncOutboxData>[];
    final expectedNewSyncOutboxData = <v2.SyncOutboxData>[];

    final oldSyncInboxData = <v1.SyncInboxData>[];
    final expectedNewSyncInboxData = <v2.SyncInboxData>[];

    final oldSyncConflictsData = <v1.SyncConflictsData>[];
    final expectedNewSyncConflictsData = <v2.SyncConflictsData>[];

    final oldBooksData = <v1.BooksData>[];
    final expectedNewBooksData = <v2.BooksData>[];

    final oldAccountsData = <v1.AccountsData>[];
    final expectedNewAccountsData = <v2.AccountsData>[];

    final oldLocalAccountBalancesData = <v1.LocalAccountBalancesData>[];
    final expectedNewLocalAccountBalancesData = <v2.LocalAccountBalancesData>[];

    final oldCategoriesData = <v1.CategoriesData>[];
    final expectedNewCategoriesData = <v2.CategoriesData>[];

    final oldTransactionsData = <v1.TransactionsData>[];
    final expectedNewTransactionsData = <v2.TransactionsData>[];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.syncStates, oldSyncStatesData);
        batch.insertAll(oldDb.syncOutbox, oldSyncOutboxData);
        batch.insertAll(oldDb.syncInbox, oldSyncInboxData);
        batch.insertAll(oldDb.syncConflicts, oldSyncConflictsData);
        batch.insertAll(oldDb.books, oldBooksData);
        batch.insertAll(oldDb.accounts, oldAccountsData);
        batch.insertAll(
          oldDb.localAccountBalances,
          oldLocalAccountBalancesData,
        );
        batch.insertAll(oldDb.categories, oldCategoriesData);
        batch.insertAll(oldDb.transactions, oldTransactionsData);
      },
      validateItems: (newDb) async {
        expect(
          expectedNewSyncStatesData,
          await newDb.select(newDb.syncStates).get(),
        );
        expect(
          expectedNewSyncOutboxData,
          await newDb.select(newDb.syncOutbox).get(),
        );
        expect(
          expectedNewSyncInboxData,
          await newDb.select(newDb.syncInbox).get(),
        );
        expect(
          expectedNewSyncConflictsData,
          await newDb.select(newDb.syncConflicts).get(),
        );
        expect(expectedNewBooksData, await newDb.select(newDb.books).get());
        expect(
          expectedNewAccountsData,
          await newDb.select(newDb.accounts).get(),
        );
        expect(
          expectedNewLocalAccountBalancesData,
          await newDb.select(newDb.localAccountBalances).get(),
        );
        expect(
          expectedNewCategoriesData,
          await newDb.select(newDb.categories).get(),
        );
        expect(
          expectedNewTransactionsData,
          await newDb.select(newDb.transactions).get(),
        );
      },
    );
  });
}
