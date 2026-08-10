import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_week1/models/mobile.dart';
import 'package:flutter_week1/models/stock_transaction.dart';
import 'package:flutter_week1/providers/mobile_provider.dart';
import 'package:flutter_week1/services/database/hive_service.dart';
import 'package:flutter_week1/services/database/mobile_database_service.dart';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;

/// Integration tests over the real Hive layer.
///
/// `HiveService.init()` normally goes through `Hive.initFlutter()`, which
/// needs the `path_provider` plugin — unavailable in a unit test. Rather
/// than mocking the plugin channel, these tests pass a real temporary
/// directory to `init(storagePath:)` and drive the same service the app
/// uses, so what is exercised here is the actual persistence path rather
/// than a stub.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late MobileProvider provider;
  final db = MobileDatabaseService();

  Mobile draft({
    String imei1 = '123456789012345',
    String? imei2,
    String brand = 'Apple',
    String model = 'iPhone 13',
    double purchasePrice = 25000,
    double sellingPrice = 29500,
  }) =>
      Mobile(
        internalId: '',
        imei1: imei1,
        imei2: imei2,
        brand: brand,
        model: model,
        variant: '128 GB',
        color: 'Blue',
        purchasePrice: purchasePrice,
        sellingPrice: sellingPrice,
      );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mobile_shop_test');
    await HiveService().init(storagePath: p.join(tempDir.path, 'hive'));
    provider = MobileProvider();
    await provider.load();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await HiveService().close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Internal ID allocation', () {
    test('the first handset gets MOB-000001', () async {
      final saved = await provider.addMobile(draft());
      expect(saved.internalId, 'MOB-000001');
    });

    test('IDs increment and never repeat', () async {
      final first = await provider.addMobile(draft(imei1: '111111111111111'));
      final second =
          await provider.addMobile(draft(imei1: '222222222222222'));
      final third =
          await provider.addMobile(draft(imei1: '333333333333333'));

      expect(first.internalId, 'MOB-000001');
      expect(second.internalId, 'MOB-000002');
      expect(third.internalId, 'MOB-000003');
      expect(
        {first.internalId, second.internalId, third.internalId}.length,
        3,
      );
    });

    test('a user-supplied ID on the draft is ignored', () async {
      // The requirement is that the ID is never entered by a user.
      final tampered = Mobile(
        internalId: 'MOB-999999',
        imei1: '123456789012345',
        brand: 'Apple',
        model: 'iPhone 13',
        variant: '128 GB',
        color: 'Blue',
        purchasePrice: 100,
        sellingPrice: 200,
      );
      final saved = await provider.addMobile(tampered);
      expect(saved.internalId, 'MOB-000001');
    });

    test('the previewed ID matches what the next save allocates', () async {
      final preview = provider.peekNextInternalId();
      final saved = await provider.addMobile(draft());
      expect(saved.internalId, preview);
    });

    test('previewing does not consume a number', () async {
      provider.peekNextInternalId();
      provider.peekNextInternalId();
      final saved = await provider.addMobile(draft());
      expect(saved.internalId, 'MOB-000001');
    });

    test('the counter survives being reconciled after a restore', () async {
      await db.restoreAll([
        Mobile(
          internalId: 'MOB-000420',
          imei1: '999999999999999',
          brand: 'Apple',
          model: 'iPhone 13',
          variant: '128 GB',
          color: 'Blue',
          purchasePrice: 100,
          sellingPrice: 200,
        ),
      ]);
      await provider.load();

      final next = await provider.addMobile(draft());
      expect(next.internalId, 'MOB-000421');
    });
  });

  group('IMEI uniqueness', () {
    test('a duplicate IMEI 1 is rejected', () async {
      await provider.addMobile(draft(imei1: '123456789012345'));

      expect(
        () => provider.addMobile(draft(imei1: '123456789012345')),
        throwsA(isA<DuplicateEntryException>()),
      );
    });

    test('the rejection names the handset already holding it', () async {
      final existing = await provider.addMobile(draft());
      try {
        await provider.addMobile(draft());
        fail('Expected a DuplicateEntryException');
      } on DuplicateEntryException catch (e) {
        expect(e.message, contains(existing.internalId));
        expect(e.field, 'imei1');
      }
    });

    test('IMEI 2 is also checked against IMEI 1 of other handsets',
        () async {
      await provider.addMobile(draft(imei1: '111111111111111'));

      expect(
        () => provider.addMobile(
          draft(imei1: '222222222222222', imei2: '111111111111111'),
        ),
        throwsA(isA<DuplicateEntryException>()),
      );
    });

    test('the same IMEI cannot be used twice on one handset', () async {
      expect(
        () => provider.addMobile(
          draft(imei1: '111111111111111', imei2: '111111111111111'),
        ),
        throwsA(isA<DuplicateEntryException>()),
      );
    });

    test('editing a handset does not trip over its own IMEI', () async {
      final saved = await provider.addMobile(draft());
      final updated = await provider.updateMobile(
        saved.copyWith(sellingPrice: 31000),
      );
      expect(updated.sellingPrice, 31000);
      expect(updated.imei1, saved.imei1);
    });
  });

  group('Scanning', () {
    test('an internal ID resolves to the handset', () async {
      final saved = await provider.addMobile(draft());
      final result = provider.resolveScan(saved.internalId);

      expect(result.isSuccess, isTrue);
      expect(result.mobile!.internalId, saved.internalId);
    });

    test('scanner whitespace and casing are tolerated', () async {
      final saved = await provider.addMobile(draft());
      expect(
        provider.resolveScan('  ${saved.internalId.toLowerCase()}\r\n')
            .isSuccess,
        isTrue,
      );
    });

    test('an IMEI also resolves, for stickerless handsets', () async {
      await provider.addMobile(draft(imei1: '123456789012345'));
      expect(provider.resolveScan('123456789012345').isSuccess, isTrue);
    });

    test('an unknown code reports "not found"', () {
      final result = provider.resolveScan('MOB-999999');
      expect(result.outcome, ScanOutcome.notFound);
      expect(result.message, 'No mobile found for this QR.');
      expect(result.canProceed, isFalse);
    });

    test('a sold handset reports "already sold" and cannot proceed',
        () async {
      final saved = await provider.addMobile(draft());
      await provider.markSold(
        saved.internalId,
        billNumber: 'INV-000001',
        soldPrice: 29500,
      );

      final result = provider.resolveScan(saved.internalId);
      expect(result.outcome, ScanOutcome.alreadySold);
      expect(result.message, 'This mobile has already been sold.');
      expect(result.canProceed, isFalse);
    });

    test('a handset in service reports unavailable', () async {
      final saved = await provider.addMobile(draft());
      await provider.changeStatus(saved.internalId, MobileStatus.service);

      final result = provider.resolveScan(saved.internalId);
      expect(result.outcome, ScanOutcome.inService);
      expect(result.canProceed, isFalse);
    });

    test('a reserved handset warns but may still proceed', () async {
      final saved = await provider.addMobile(draft());
      await provider.changeStatus(
        saved.internalId,
        MobileStatus.reserved,
        reservedFor: 'Anita',
      );

      final result = provider.resolveScan(saved.internalId);
      expect(result.outcome, ScanOutcome.reserved);
      expect(result.canProceed, isTrue);
    });
  });

  group('Selling', () {
    test('marks the exact handset sold, not the model', () async {
      final first = await provider.addMobile(draft(imei1: '111111111111111'));
      await provider.addMobile(draft(imei1: '222222222222222'));

      await provider.markSold(
        first.internalId,
        billNumber: 'INV-000001',
        soldPrice: 29000,
      );

      expect(provider.soldCount, 1);
      expect(provider.inStockCount, 1);
      expect(provider.getById(first.internalId)!.status, MobileStatus.sold);
    });

    test('records the price it actually fetched and its bill', () async {
      final saved = await provider.addMobile(draft());
      await provider.markSold(
        saved.internalId,
        billNumber: 'INV-000007',
        soldPrice: 28000,
      );

      final sold = provider.getById(saved.internalId)!;
      expect(sold.soldPrice, 28000);
      expect(sold.billNumber, 'INV-000007');
      expect(sold.soldDate, isNotNull);
      // Realised profit uses what it sold for, not the list price.
      expect(sold.realisedProfit, 3000);
    });

    test('a sold handset cannot be flipped back to in stock', () async {
      final saved = await provider.addMobile(draft());
      await provider.markSold(
        saved.internalId,
        billNumber: 'INV-000001',
        soldPrice: 29500,
      );

      expect(
        () => provider.changeStatus(saved.internalId, MobileStatus.inStock),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('a sold handset cannot be deleted', () async {
      final saved = await provider.addMobile(draft());
      await provider.markSold(
        saved.internalId,
        billNumber: 'INV-000001',
        soldPrice: 29500,
      );

      expect(
        () => provider.deleteMobile(saved.internalId),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('a return is allowed and clears the sale details', () async {
      final saved = await provider.addMobile(draft());
      await provider.markSold(
        saved.internalId,
        billNumber: 'INV-000001',
        soldPrice: 29500,
      );
      await provider.changeStatus(
        saved.internalId,
        MobileStatus.returned,
      );

      final returned = provider.getById(saved.internalId)!;
      expect(returned.status, MobileStatus.returned);
      expect(returned.soldDate, isNull);
      expect(returned.soldPrice, isNull);
    });
  });

  group('Filtering and search', () {
    setUp(() async {
      await provider.addMobile(
        draft(imei1: '111111111111111', brand: 'Apple', model: 'iPhone 13'),
      );
      await provider.addMobile(
        draft(imei1: '222222222222222', brand: 'Samsung', model: 'S21'),
      );
      final third = await provider.addMobile(
        draft(imei1: '333333333333333', brand: 'Apple', model: 'iPhone 12'),
      );
      await provider.changeStatus(third.internalId, MobileStatus.reserved);
    });

    test('search narrows by brand', () {
      provider.setSearch('samsung');
      expect(provider.mobiles.length, 1);
      expect(provider.mobiles.single.brand, 'Samsung');
    });

    test('search narrows by IMEI', () {
      provider.setSearch('222222222222222');
      expect(provider.mobiles.length, 1);
    });

    test('status filter narrows to that status', () {
      provider.setStatusFilter(MobileStatus.reserved);
      expect(provider.mobiles.length, 1);
      expect(provider.mobiles.single.status, MobileStatus.reserved);
    });

    test('brand filter and search combine', () {
      provider.setBrandFilter('Apple');
      provider.setSearch('iphone 12');
      expect(provider.mobiles.length, 1);
    });

    test('clearing filters restores the full list', () {
      provider.setSearch('samsung');
      provider.setStatusFilter(MobileStatus.sold);
      provider.clearFilters();
      expect(provider.mobiles.length, 3);
      expect(provider.hasActiveFilters, isFalse);
    });

    test('counts by status reflect the stock', () {
      expect(provider.inStockCount, 2);
      expect(provider.reservedCount, 1);
      expect(provider.soldCount, 0);
      expect(provider.totalCount, 3);
    });

    test('brands are listed alphabetically without duplicates', () {
      expect(provider.brands, ['Apple', 'Samsung']);
    });
  });

  group('Stock history', () {
    test('adding a handset writes an audit entry', () async {
      final saved = await provider.addMobile(draft());
      final history = provider.historyFor(saved.internalId);

      expect(history, isNotEmpty);
      expect(history.first.type, StockTransactionType.added);
    });

    test('a status change is recorded with both statuses', () async {
      final saved = await provider.addMobile(draft());
      await provider.changeStatus(saved.internalId, MobileStatus.service);

      final history = provider.historyFor(saved.internalId);
      final entry = history.firstWhere(
        (t) => t.type == StockTransactionType.sentToService,
      );
      expect(entry.fromStatus, MobileStatus.inStock);
      expect(entry.toStatus, MobileStatus.service);
    });

    test('a sale is recorded against its bill number', () async {
      final saved = await provider.addMobile(draft());
      await provider.markSold(
        saved.internalId,
        billNumber: 'INV-000009',
        soldPrice: 29000,
      );

      final entry = provider
          .historyFor(saved.internalId)
          .firstWhere((t) => t.type == StockTransactionType.sold);
      expect(entry.billNumber, 'INV-000009');
      expect(entry.amount, 29000);
    });
  });

  group('Persistence', () {
    test('handsets survive a provider reload', () async {
      final saved = await provider.addMobile(draft());

      final reloaded = MobileProvider();
      await reloaded.load();

      expect(reloaded.totalCount, 1);
      expect(reloaded.getById(saved.internalId), isNotNull);
    });
  });
}
