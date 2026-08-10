import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_week1/models/bill_item.dart';
import 'package:flutter_week1/models/mobile.dart';
import 'package:flutter_week1/services/billing/bill_calculation_service.dart';

BillItem item({
  String id = 'MOB-000001',
  double price = 10000,
  double lineDiscount = 0,
  double purchasePrice = 8000,
}) =>
    BillItem(
      mobileInternalId: id,
      brand: 'Apple',
      model: 'iPhone 13',
      variant: '128 GB',
      color: 'Blue',
      imei1: '123456789012345',
      price: price,
      lineDiscount: lineDiscount,
      purchasePrice: purchasePrice,
    );

void main() {
  const calculator = BillCalculationService();

  group('Empty bill', () {
    test('produces all-zero totals', () {
      final totals = calculator.calculate(items: []);
      expect(totals.grandTotal, 0);
      expect(totals.subtotal, 0);
      expect(totals.isEmpty, isTrue);
    });
  });

  group('Subtotal', () {
    test('sums the line prices', () {
      final totals = calculator.calculate(
        items: [item(price: 10000), item(id: 'MOB-2', price: 15000)],
      );
      expect(totals.grossSubtotal, 25000);
      expect(totals.grandTotal, 25000);
    });

    test('per-line discounts reduce the subtotal', () {
      final totals = calculator.calculate(
        items: [item(price: 10000, lineDiscount: 500)],
      );
      expect(totals.grossSubtotal, 10000);
      expect(totals.lineDiscountTotal, 500);
      expect(totals.subtotal, 9500);
      expect(totals.grandTotal, 9500);
    });
  });

  group('Bill discount', () {
    test('is applied after line discounts', () {
      final totals = calculator.calculate(
        items: [item(price: 10000, lineDiscount: 500)],
        billDiscount: 1000,
      );
      expect(totals.subtotal, 9500);
      expect(totals.billDiscount, 1000);
      expect(totals.grandTotal, 8500);
    });

    test('is capped at the subtotal so a bill can never go negative', () {
      final totals = calculator.calculate(
        items: [item(price: 10000)],
        billDiscount: 99999,
      );
      expect(totals.billDiscount, 10000);
      expect(totals.grandTotal, 0);
    });

    test('a negative discount is ignored', () {
      final totals = calculator.calculate(
        items: [item(price: 10000)],
        billDiscount: -500,
      );
      expect(totals.billDiscount, 0);
      expect(totals.grandTotal, 10000);
    });
  });

  group('Tax', () {
    test('applies to the amount left after discounts', () {
      final totals = calculator.calculate(
        items: [item(price: 10000)],
        billDiscount: 2000,
        taxPercentage: 10,
      );
      expect(totals.taxableAmount, 8000);
      expect(totals.taxAmount, 800);
      expect(totals.grandTotal, 8800);
    });

    test('is clamped to a sane percentage range', () {
      final over = calculator.calculate(
        items: [item(price: 100)],
        taxPercentage: 500,
      );
      expect(over.taxPercentage, 100);

      final under = calculator.calculate(
        items: [item(price: 100)],
        taxPercentage: -10,
      );
      expect(under.taxPercentage, 0);
    });
  });

  group('Rounding', () {
    test('rounds the total to a whole rupee when asked', () {
      // 9999 + 7.5% = 10748.93, which is not already whole.
      final totals = calculator.calculate(
        items: [item(price: 9999)],
        taxPercentage: 7.5,
        roundToWholeRupee: true,
      );
      expect(totals.grandTotal, 10749);
      expect(totals.hasRoundOff, isTrue);
    });

    test('leaves paise intact when rounding is off', () {
      final totals = calculator.calculate(
        items: [item(price: 9999)],
        taxPercentage: 7.5,
      );
      expect(totals.grandTotal, closeTo(10748.93, 0.001));
      expect(totals.hasRoundOff, isFalse);
    });

    test('an already-whole total is unchanged by rounding', () {
      final totals = calculator.calculate(
        items: [item(price: 10000)],
        taxPercentage: 7.5,
        roundToWholeRupee: true,
      );
      expect(totals.grandTotal, 10750);
      expect(totals.hasRoundOff, isFalse);
    });

    test('the round-off records the adjustment actually made', () {
      final totals = calculator.calculate(
        items: [item(price: 999.55)],
        roundToWholeRupee: true,
      );
      expect(totals.grandTotal, 1000);
      expect(totals.roundOff, closeTo(0.45, 0.001));
    });
  });

  group('Payment', () {
    test('change is only due when the customer overpays', () {
      expect(calculator.changeDue(1000, 1500), 500);
      expect(calculator.changeDue(1000, 1000), 0);
      expect(calculator.changeDue(1000, 800), 0);
    });

    test('balance is only due when the customer underpays', () {
      expect(calculator.balanceDue(1000, 800), 200);
      expect(calculator.balanceDue(1000, 1000), 0);
      expect(calculator.balanceDue(1000, 1500), 0);
    });
  });

  group('Discount conversion', () {
    test('percentage converts to a rupee amount', () {
      expect(calculator.discountFromPercentage(10000, 10), 1000);
    });

    test('rupee amount converts back to a percentage', () {
      expect(calculator.percentageFromDiscount(10000, 1000), 10);
    });

    test('a zero subtotal converts to zero percent, not NaN', () {
      expect(calculator.percentageFromDiscount(0, 500), 0);
    });
  });

  group('Admin-only figures', () {
    test('cost sums the purchase prices', () {
      final items = [
        item(purchasePrice: 8000),
        item(id: 'MOB-2', purchasePrice: 12000),
      ];
      expect(calculator.totalCost(items), 20000);
    });

    test('profit excludes tax, which was never the shop earnings', () {
      final items = [item(price: 10000, purchasePrice: 8000)];
      final totals = calculator.calculate(
        items: items,
        taxPercentage: 18,
      );
      // Tax adds 1800 to the total but nothing to the margin.
      expect(totals.grandTotal, 11800);
      expect(calculator.profit(items, totals), 2000);
    });

    test('a discount comes out of the shop margin', () {
      final items = [item(price: 10000, purchasePrice: 8000)];
      final totals =
          calculator.calculate(items: items, billDiscount: 500);
      expect(calculator.profit(items, totals), 1500);
    });

    test('selling below cost reports a negative profit', () {
      final items = [item(price: 7000, purchasePrice: 8000)];
      final totals = calculator.calculate(items: items);
      expect(calculator.profit(items, totals), -1000);
    });
  });

  group('BillItem', () {
    test('a snapshot copies the handset details onto the line', () {
      final mobile = Mobile(
        internalId: 'MOB-000127',
        imei1: '123456789012345',
        brand: 'Apple',
        model: 'iPhone 13',
        variant: '128 GB',
        color: 'Blue',
        purchasePrice: 25000,
        sellingPrice: 29500,
      );
      final line = BillItem.fromMobile(mobile);

      expect(line.mobileInternalId, 'MOB-000127');
      expect(line.price, 29500);
      expect(line.purchasePrice, 25000);
      expect(line.total, 29500);
      expect(line.profit, 4500);
    });

    test('a line total never goes below zero', () {
      expect(item(price: 100, lineDiscount: 500).total, 0);
    });

    test('legacy product lines still deserialise', () {
      // Bills written by the original billing app used different keys.
      final legacy = BillItem.fromJson({
        'productId': 'abc-123',
        'productName': 'Old Product',
        'price': 500,
      });
      expect(legacy.mobileInternalId, 'abc-123');
      expect(legacy.model, 'Old Product');
      expect(legacy.price, 500);
    });
  });
}
