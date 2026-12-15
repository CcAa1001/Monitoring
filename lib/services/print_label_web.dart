import 'dart:js_interop';

import 'package:qr/qr.dart';
import 'package:web/web.dart' as web;

import '../models/item.dart';

const canPrintLabel = true;

bool printLabel(Item item) {
  final qr = QrImage(QrCode.fromData(data: item.qrCode, errorCorrectLevel: QrErrorCorrectLevel.M));
  final popup = web.window.open('', '_blank');
  if (popup == null) return false;
  final doc = popup.document;
  doc.title = item.qrCode;
  final body = doc.body!;
  body.style.cssText = 'font:12pt sans-serif; text-align:center; width:65mm; overflow-wrap:anywhere';
  final size = (qr.moduleCount + 8) * 8;
  final canvas = doc.createElement('canvas') as web.HTMLCanvasElement;
  canvas.width = size;
  canvas.height = size;
  canvas.style.width = '40mm';
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  ctx.fillStyle = '#ffffff'.toJS;
  ctx.fillRect(0, 0, size, size);
  ctx.fillStyle = '#000000'.toJS;
  for (int row = 0; row < qr.moduleCount; row++) {
    for (int col = 0; col < qr.moduleCount; col++) {
      if (qr.isDark(row, col)) ctx.fillRect((col + 4) * 8, (row + 4) * 8, 8, 8);
    }
  }
  body.appendChild(canvas);
  body.appendChild(doc.createElement('div')..textContent = item.qrCode);
  body.appendChild(doc.createElement('strong')..textContent = item.name);
  popup.focus();
  popup.print();
  return true;
}
