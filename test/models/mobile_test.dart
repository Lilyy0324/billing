import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_week1/models/mobile.dart';
import 'package:flutter_week1/utils/id_generator.dart';
import 'package:flutter_week1/utils/validators.dart';

Mobile buildMobile({
  String internalId = 'MOB-000001',
  String imei1 = '123456789012345',
  double purchasePrice = 25000,
  double sellingPrice = 29500,
  MobileStatus status = MobileStatus.inStock,
  double? soldPrice,
}) =>
    Mobile(
      internalId: internalId,
      imei1: imei1,
      brand: 'Apple',
      model: 'iPhone 13',
      variant: '128 GB',
      color: 'Blue',
      purchasePrice: purchasePrice,
      sellingPrice: sellingPrice,
      status: status,
      soldPrice: soldPrice,
    );

void main() {
  group('Mobile profit', () {
    test('expected profit is selling minus purchase', () {
      expect(buildMobile().expectedProfit, 4500);
    });

    test('unsold handsets have realised no profit', () {
      // The requirement is explicit: profit counts only once sold.
      expect(buildMobile().realisedProfit, 0);
    });

    test('realised profit uses the price it actually sold for', () {
      final sold = buildMobile(
        status: MobileStatus.sold,
        soldPrice: 28000,
      );
      expect(sold.realisedProfit, 3000);
    });

    test('realised profit falls back to the listed price', () {
      final sold = buildMobile(status: MobileStatus.sold);
      expect(sold.realisedProfit, 4500);
    });

    test('a zero-cost handset does not divide by zero', () {
      expect(buildMobile(purchasePrice: 0).expectedMarginPercent, 0);
    });

    test('a loss-making handset reports a negative profit', () {
      expect(buildMobile(sellingPrice: 20000).expectedProfit, -5000);
    });
  });

  group('Mobile status', () {
    test('new handsets default to IN STOCK', () {
      expect(buildMobile().status, MobileStatus.inStock);
    });

    test('reserved handsets remain sellable after confirmation', () {
      expect(MobileStatus.reserved.isSellable, isTrue);
    });

    test('sold handsets are not sellable and not on hand', () {
      expect(MobileStatus.sold.isSellable, isFalse);
      expect(MobileStatus.sold.isOnHand, isFalse);
    });

    test('handsets in service are not sellable but are still on hand', () {
      expect(MobileStatus.service.isSellable, isFalse);
      expect(MobileStatus.service.isOnHand, isTrue);
    });

    test('unknown stored values fall back to IN STOCK', () {
      expect(MobileStatus.fromJson('nonsense'), MobileStatus.inStock);
      expect(MobileStatus.fromJson(null), MobileStatus.inStock);
    });
  });

  group('Identity', () {
    test('the QR payload is the internal ID and nothing else', () {
      // Keeping business data out of the QR is what lets a handset be
      // re-priced without reprinting its sticker.
      final mobile = buildMobile();
      expect(mobile.qrPayload, 'MOB-000001');
      expect(mobile.qrPayload.contains(mobile.imei1), isFalse);
    });

    test('identity is the internal ID, not the field values', () {
      final a = buildMobile(imei1: '111111111111111');
      final b = buildMobile(imei1: '222222222222222');
      expect(a, equals(b));
    });

    test('two handsets of the same model are distinct records', () {
      final first = buildMobile(internalId: 'MOB-000101');
      final second = buildMobile(internalId: 'MOB-000102');
      expect(first, isNot(equals(second)));
    });
  });

  group('Search', () {
    test('matches on internal ID, IMEI, brand and colour', () {
      final mobile = buildMobile();
      expect(mobile.matches('mob-000001'), isTrue);
      expect(mobile.matches('123456789'), isTrue);
      expect(mobile.matches('apple'), isTrue);
      expect(mobile.matches('blue'), isTrue);
      expect(mobile.matches('samsung'), isFalse);
    });

    test('an empty query matches everything', () {
      expect(buildMobile().matches(''), isTrue);
    });
  });

  group('Serialisation', () {
    test('a full round trip preserves every field', () {
      final original = Mobile(
        internalId: 'MOB-000127',
        imei1: '123456789012345',
        imei2: '123456789012346',
        brand: 'Samsung',
        model: 'Galaxy S21',
        variant: '256 GB',
        color: 'Phantom Grey',
        ram: '8 GB',
        batteryHealth: 89,
        condition: const MobileCondition(overall: 'Good', display: 'Excellent'),
        accessories: const ['Charger', 'Original Box'],
        serialNumber: 'SN-1234',
        warranty: '3 months shop warranty',
        sellerSource: 'Walk-in',
        notes: 'Minor scuff on the frame',
        purchasePrice: 30000,
        sellingPrice: 35000,
        status: MobileStatus.reserved,
        reservedFor: 'Anita',
      );

      final restored = Mobile.fromJson(original.toJson());

      expect(restored.internalId, original.internalId);
      expect(restored.imei2, original.imei2);
      expect(restored.batteryHealth, 89);
      expect(restored.accessories, containsAll(['Charger', 'Original Box']));
      expect(restored.condition.overall, 'Good');
      expect(restored.condition.display, 'Excellent');
      expect(restored.status, MobileStatus.reserved);
      expect(restored.reservedFor, 'Anita');
      expect(restored.expectedProfit, 5000);
    });

    test('optional fields survive as null rather than empty strings', () {
      final restored = Mobile.fromJson(buildMobile().toJson());
      expect(restored.imei2, isNull);
      expect(restored.batteryHealth, isNull);
      expect(restored.condition.isEmpty, isTrue);
    });
  });

  group('MobileCondition', () {
    test('an unassessed condition is empty and stores nothing', () {
      expect(MobileCondition.empty.isEmpty, isTrue);
      expect(MobileCondition.empty.toJson(), isEmpty);
    });

    test('blank strings count as unassessed', () {
      const condition = MobileCondition(overall: '   ', display: '');
      expect(condition.isEmpty, isTrue);
    });

    test('only assessed parts are listed', () {
      const condition = MobileCondition(overall: 'Good', camera: 'Average');
      expect(condition.filled.keys, ['Overall', 'Camera']);
    });
  });

  group('Internal ID generation', () {
    test('sequence numbers format with six digits', () {
      expect(IdGenerator.formatMobileId(1), 'MOB-000001');
      expect(IdGenerator.formatMobileId(127), 'MOB-000127');
    });

    test('numbers beyond the padding widen rather than wrap', () {
      // Wrapping would silently reuse an ID that is already on a sticker.
      expect(IdGenerator.formatMobileId(1234567), 'MOB-1234567');
    });

    test('IDs parse back to their sequence number', () {
      expect(IdGenerator.parseMobileId('MOB-000127'), 127);
    });

    test('non-IDs parse to null', () {
      expect(IdGenerator.parseMobileId('123456789012345'), isNull);
      expect(IdGenerator.parseMobileId('INV-000001'), isNull);
      expect(IdGenerator.parseMobileId(null), isNull);
    });

    test('scanner noise is stripped before parsing', () {
      expect(IdGenerator.parseMobileId('  mob-000127\r\n '), 127);
    });
  });

  group('IMEI validation', () {
    test('IMEI 1 is required', () {
      expect(Validators.imei1(''), isNotNull);
      expect(Validators.imei1(null), isNotNull);
    });

    test('IMEI 2 is optional', () {
      expect(Validators.imei2(''), isNull);
      expect(Validators.imei2(null), isNull);
    });

    test('letters are rejected', () {
      expect(Validators.imei1('12345678901234A'), contains('digits only'));
    });

    test('wrong lengths are rejected', () {
      expect(Validators.imei1('12345'), isNotNull);
      expect(Validators.imei1('1234567890123456789'), isNotNull);
    });

    test('valid lengths are accepted', () {
      expect(Validators.imei1('123456789012345'), isNull);
      expect(Validators.imei1('1234567890123456'), isNull);
    });

    test('Luhn recognises a valid check digit', () {
      // 490154203237518 is the standard IMEI example and passes Luhn.
      expect(Validators.passesLuhn('490154203237518'), isTrue);
      expect(Validators.passesLuhn('490154203237519'), isFalse);
    });
  });

  group('Battery health', () {
    test('is optional', () {
      expect(Validators.batteryHealth(''), isNull);
      expect(Validators.batteryHealth(null), isNull);
    });

    test('accepts 0 to 100, with or without a percent sign', () {
      expect(Validators.batteryHealth('89'), isNull);
      expect(Validators.batteryHealth('89%'), isNull);
      expect(Validators.batteryHealth('100'), isNull);
    });

    test('rejects out-of-range and non-numeric values', () {
      expect(Validators.batteryHealth('101'), isNotNull);
      expect(Validators.batteryHealth('-1'), isNotNull);
      expect(Validators.batteryHealth('good'), isNotNull);
    });
  });
}
