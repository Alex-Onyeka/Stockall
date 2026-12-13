import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';

import '../staff_report_fixtures.dart';
import 'staff_services_fixtures.dart';

// Services by Staff: who did what, on which day, and what is still
// owed for it.

void main() {
  List<String> rows(
    List<StaffServiceLine> lines, {
    ReceiptsReportPeriod period = allTime,
    StaffServicesFilters? filters,
  }) => summary(
    StaffServices.rows(
      lines.where(
        (l) =>
            l.inPeriod(period) &&
            (filters ?? StaffServicesFilters()).matches(l),
      ),
    ),
  );

  group('grouping', () {
    test('a row per person, per service inside; Unassigned last', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            done('Braids', value: 8000),
            done('Massage', value: 5000, quantity: 1.5, unit: 'Hour'),
            done('Braids', staff: null, value: 100),
          ]),
          receipt('r2', [
            done('Massage', value: 3000, quantity: 1, unit: 'Hour'),
            done('Braids', staff: chi, value: 7000),
          ]),
        ],
      );
      final out = StaffServices.rows(lines);
      expect(summary(out), [
        'Ada Obi: 3 for 16000.0',
        'Chi: 1 for 7000.0',
        'Unassigned: 1 for 100.0',
      ]);
      final adas = out.first.services;
      expect([for (final s in adas) '${s.name} ${s.count} ${s.quantityLabel}'], [
        'Braids 1 1 Session',
        'Massage 2 2.5 Hours',
      ]);
      expect(out.first.quantity, 3.5);
      final t = StaffServicesTotals.of(out);
      expect((t.staff, t.count, t.value), (2, 5, 23100.0));
    });

    test('two people with one name stay apart', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [done('Braids'), done('Braids', staff: chi)]),
        ],
        staffNames: {ada: 'Ada', chi: 'Ada'},
      );
      expect(rows(lines), ['Ada: 1 for 1000.0', 'Ada: 1 for 1000.0']);
    });

    test('a staff member and a sub-staff never share a row', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            done('Braids', staff: 'real_user:x', savedName: 'X'),
            done('Braids', staff: 'sub_staff:x', savedName: 'X'),
          ]),
        ],
      );
      expect(StaffServices.rows(lines), hasLength(2));
    });

    test('names: as they are now, else the last one saved', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            done('Braids', savedName: 'Ada Old'),
            done('Braids', staff: 'sub_staff:gone', savedName: 'Dupe Old'),
          ], at: oct(1)),
          receipt('r2', [
            done('Braids', staff: 'sub_staff:gone', savedName: 'Dupe New'),
          ], at: oct(2)),
        ],
      );
      expect(rows(lines), ['Ada Obi: 1 for 1000.0', 'Dupe New: 2 for 2000.0']);
    });

    test('a service sold in two units has a line for each', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            done('Braids', quantity: 2, unit: 'Hour'),
            done('Braids', quantity: 3),
          ]),
        ],
      );
      final services = StaffServices.rows(lines).single.services;
      expect(services.map((s) => s.quantityLabel), ['2 Hours', '3 Sessions']);
    });

    test('sorting; Unassigned stays last', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            done('Braids', value: 500),
            done('Braids', staff: bayo, value: 900),
            done('Braids', staff: null, value: 9999),
          ]),
        ],
      );
      List<String> by(StaffServicesSortField f, bool asc) => [
        for (final r in StaffServices.rows(lines, sortField: f, ascending: asc))
          r.name,
      ];
      expect(by(StaffServicesSortField.value, false), [
        'Bayo Ade',
        'Ada Obi',
        'Unassigned',
      ]);
      expect(by(StaffServicesSortField.value, true), [
        'Ada Obi',
        'Bayo Ade',
        'Unassigned',
      ]);
      expect(by(StaffServicesSortField.name, false).first, 'Bayo Ade');
      for (final f in StaffServicesSortField.values) {
        expect(by(f, true).last, 'Unassigned');
      }
    });
  });

  group('what counts', () {
    test('not Cancelled, No Show, void lines or items', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            done('Braids'),
            done('Braids', status: 'cancelled'),
            done('Braids', status: 'no_show'),
            done('Braids', isVoid: true),
            saleLine(revenue: 700),
            for (final s in ['booked', 'in_progress', null])
              done('Braids', status: s),
          ]),
        ],
      );
      expect(rows(lines), ['Ada Obi: 4 for 4000.0']);
    });

    test('an invoice once, not again for its payments; a delivery counts', () {
      final lines = linesOf(
        receipts: [
          receipt('p1', [done('Braids')], type: 2, invoiceUuid: 'i1'),
          receipt('p2', [done('Braids')], type: 2, invoiceUuid: 'i1'),
          receipt('d1', [done('Cut')], type: 3, orderUuid: 'o1'),
        ],
        invoices: [
          testInvoice(uuid: 'i1', total: 2000, items: [done('Braids')]),
          testInvoice(uuid: 'i9', shopId: 2, items: [done('Braids')]),
        ],
      );
      expect(rows(lines), ['Ada Obi: 2 for 2000.0']);
    });

    test('unpaid: the invoice\'s unpaid share of each service', () {
      final invoice = testInvoice(
        uuid: 'i1',
        total: 10000,
        items: [
          done('Braids', value: 8000),
          done('Wash', staff: bayo, value: 2000),
        ],
      );
      double unpaid(double paid) =>
          StaffServices.rows(
            linesOf(
              invoices: [invoice],
              receipts: [
                if (paid > 0)
                  invoicePayment(
                    uuid: 'p1',
                    invoiceUuid: 'i1',
                    cash: paid / 2,
                    account: paid / 2,
                  ),
                receipt('r1', [done('Braids')]),
              ],
            ),
          ).first.unpaid;
      expect(unpaid(0), 8000);
      expect(unpaid(5000), 4000);
      expect(unpaid(10000), 0);
      expect(unpaid(12000), 0);
    });
  });

  group('the day it counts on', () {
    final period = ReceiptsReportPeriod.day(DateTime(2026, 10, 17));
    List<String> on(DateTime soldAt, {DateTime? at}) => rows(
      linesOf(
        receipts: [
          receipt('r1', [done('Braids', at: at)], at: soldAt),
        ],
      ),
      period: period,
    );

    test('a walk-in: the day of the sale, as the other reports', () {
      expect(on(oct(17, 0, 0)), hasLength(1));
      expect(on(oct(17, 23, 59)), hasLength(1));
      expect(on(oct(18, 0, 0)), isEmpty);
      expect(on(oct(16, 23, 59)), isEmpty);
    });

    test('an appointment: its own date, whenever it was paid', () {
      expect(on(oct(1), at: oct(17, 10)), hasLength(1));
      expect(on(oct(17), at: oct(20, 10)), isEmpty);
      expect(on(oct(1), at: oct(18, 0, 30)), isEmpty);
      expect(on(oct(1), at: oct(17, 0, 30)), hasLength(1));
      expect(on(oct(1), at: oct(17, 23, 59)), hasLength(1));
    });

    test('a range includes both ends', () {
      final lines = linesOf(
        receipts: [
          receipt('r1', [
            for (final d in [15, 16, 18, 19]) done('Braids', at: oct(d)),
          ]),
        ],
      );
      expect(
        rows(lines, period: ReceiptsReportPeriod.range(oct(16), oct(18))),
        ['Ada Obi: 2 for 2000.0'],
      );
    });
  });

  group('filters', () {
    final lines = linesOf(
      receipts: [
        receipt('r1', [
          done('Braids', value: 1),
          done('Wash', value: 10, status: 'booked'),
          done('Wash', staff: bayo, value: 100, status: null),
          done('Braids', staff: null, value: 1000),
        ]),
        receipt(
          'r2',
          [done('Braids', value: 10000)],
          department: 'd1',
          departmentName: 'Salon',
        ),
      ],
    );
    double value(StaffServicesFilters f) => lines
        .where(f.matches)
        .fold(0, (sum, l) => sum + l.value);

    test('each on its own, and together', () {
      expect(value(StaffServicesFilters()), 11111);
      expect(value(StaffServicesFilters(staffKey: ada)), 10011);
      expect(value(StaffServicesFilters(staffKey: unassigned)), 1000);
      expect(value(StaffServicesFilters(serviceKey: 'svc-wash')), 110);
      expect(value(StaffServicesFilters(statusKey: 'booked')), 10);
      expect(
        value(StaffServicesFilters(statusKey: staffServicesNoneKey)),
        100,
      );
      expect(value(StaffServicesFilters(departmentKey: 'd1')), 10000);
      expect(
        value(StaffServicesFilters(departmentKey: staffServicesNoneKey)),
        1111,
      );
      expect(value(StaffServicesFilters(search: 'bayo')), 100);
      expect(value(StaffServicesFilters(search: 'WASH')), 110);
      expect(
        value(StaffServicesFilters(staffKey: ada, serviceKey: 'svc-wash')),
        10,
      );
    });

    test('count and clear', () {
      final f = StaffServicesFilters(search: 'x', staffKey: ada, statusKey: 'b');
      expect(f.activeCount, 2);
      f.clearAll();
      expect(f.hasAnything, isFalse);
    });

    test('choices by name, Unassigned last', () {
      final staff = StaffServices.options(
        lines,
        key: (l) => l.staffKey,
        label: (l) => l.staffName,
        last: unassigned,
      );
      expect(staff.values, ['Ada Obi', 'Bayo Ade', 'Unassigned']);
    });
  });

  group('access', () {
    final receipts = [
      // Bayo sold it, Ada did it.
      receipt('r1', [
        done('Braids', value: 1),
        done('Braids', staff: bayo, value: 10),
        done('Braids', staff: null, value: 100),
      ], staffId: 'staff-b'),
      // Ada sold it, Bayo did it.
      receipt('r2', [done('Braids', staff: bayo, value: 1000)]),
    ];

    test('without View All Transactions: only what they did', () {
      final own = linesOf(
        receipts: receipts,
        access: staffAccess(canViewAllTransactions: false),
      );
      expect(rows(own), ['Ada Obi: 1 for 1.0']);
      final nobody = linesOf(
        receipts: receipts,
        access: staffAccess(
          canViewAllTransactions: false,
          currentUserId: null,
        ),
      );
      expect(nobody, isEmpty);
    });

    test('departments, as on the Staff Report', () {
      final inDepartments = [
        receipt('r1', [done('Braids', value: 1)], department: 'd1'),
        receipt('r2', [done('Braids', value: 10)], department: 'd2'),
        receipt('r3', [done('Braids', value: 100)]),
      ];
      final invoices = [
        testInvoice(
          uuid: 'i1',
          departmentUuid: 'd2',
          items: [done('Braids', value: 1000)],
        ),
      ];
      double value({bool on = true, bool all = true, String? current}) =>
          linesOf(
            receipts: inDepartments,
            invoices: invoices,
            access: staffAccess(
              departmentsEnabled: on,
              canViewAllDepartments: all,
              currentDepartmentUuid: current,
            ),
          ).fold(0, (sum, l) => sum + l.value);
      expect(value(on: false), 1111);
      expect(value(), 1111);
      expect(value(current: 'd2'), 1010);
      expect(value(all: false, current: 'd1'), 1);
      expect(value(all: false), 100);
    });
  });
}
