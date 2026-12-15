import 'item.dart';
import 'pairing_session.dart';

/// One physical handover, confirmed by the operator at the workstation.
class Handover {
  Handover({
    required this.borrow,
    required this.operatorName,
    required List<HandoverLine> lines,
    this.borrower,
    this.due,
    this.station,
  }) : lines = List.unmodifiable(lines) {
    if (lines.isEmpty ||
        operatorName.trim().isEmpty ||
        lines.map((l) => l.item.id).toSet().length != lines.length ||
        lines.any(
          (l) =>
              l.destination.trim().isEmpty ||
              (l.item.status == ItemStatus.available) != borrow ||
              (l.phone && station == null),
        )) {
      throw ArgumentError('Invalid handover');
    }
    if (borrow &&
        ((borrower?.trim() ?? '').isEmpty ||
            due == null ||
            !due!.isAfter(DateTime.now()) ||
            lines.any((l) => l.destination != lines.first.destination))) {
      throw ArgumentError('Choose one borrower, destination and due date');
    }
  }

  final bool borrow;
  final String operatorName;
  final List<HandoverLine> lines;
  final String? borrower;
  final DateTime? due;
  final String? station;

  PairActionMode get mode => borrow ? PairActionMode.borrow : PairActionMode.returnItem;

  Map<String, dynamic> toRpc() => {
    'p_mode': borrow ? 'borrow' : 'return',
    'p_operator': operatorName,
    'p_borrower': borrow ? borrower!.trim() : null,
    'p_due': borrow ? due!.toUtc().toIso8601String() : null,
    'p_code': station,
    'p_rows': [
      for (final l in lines)
        {
          'id': l.item.id,
          'qr': l.item.qrCode,
          'from': l.item.currentLocation,
          'version': l.item.sourceVersion ?? l.item.updatedAt?.toUtc().toIso8601String(),
          'dest': l.destination,
          'note': l.note,
          'phone': l.phone,
        },
    ],
  };
}

class HandoverLine {
  const HandoverLine(this.item, this.destination, {this.note, this.phone = false});
  final Item item;
  final String destination;
  final String? note;
  final bool phone;
}

/// The chosen calendar day is included, in workstation local time.
DateTime endOfLoanDay(DateTime day) =>
    DateTime(day.year, day.month, day.day + 1).subtract(const Duration(milliseconds: 1));
