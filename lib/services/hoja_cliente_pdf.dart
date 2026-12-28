import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/firma.dart';
import 'dibujo_caja.dart';
import 'resumen_cliente.dart';

enum FormatoHoja {
  a4('Hoja A4'),
  ticket('Ticket 80 mm');

  final String etiqueta;
  const FormatoHoja(this.etiqueta);

  PdfPageFormat get pagina => switch (this) {
    FormatoHoja.a4 => PdfPageFormat.a4.copyWith(
      marginLeft: 0,
      marginRight: 0,
      marginTop: 0,
      marginBottom: 0,
    ),
    FormatoHoja.ticket => const PdfPageFormat(
      80 * PdfPageFormat.mm,
      double.infinity,
      marginAll: 4 * PdfPageFormat.mm,
    ),
  };
}

const _tinta = PdfColor.fromInt(0xff12303d);
const _suave = PdfColor.fromInt(0xff4d6873);
const _acento = PdfColor.fromInt(0xff1b5a78);
const _celeste = PdfColor.fromInt(0xffe3f0f6);
const _crema = PdfColor.fromInt(0xfffaf4e6);
const _linea = PdfColor.fromInt(0xffd9e4e9);

const _aviso =
    'Esta constancia resume el trabajo realizado. '
    'No es un comprobante de pago.';

/// Letras de Windows para el documento. Si no están, se usa Helvetica.
class LetrasHoja {
  final pw.Font normal, fuerte, titulo;
  const LetrasHoja(this.normal, this.fuerte, this.titulo);

  static LetrasHoja? _cache;

  static Future<LetrasHoja> cargar() async {
    if (_cache != null) return _cache!;
    Future<pw.Font?> leer(String archivo) async {
      try {
        final raiz = Platform.environment['WINDIR'] ?? r'C:\Windows';
        final b = await File('$raiz\\Fonts\\$archivo').readAsBytes();
        return pw.Font.ttf(ByteData.sublistView(b));
      } catch (_) {
        return null;
      }
    }

    final normal = await leer('segoeui.ttf') ?? pw.Font.helvetica();
    final fuerte = await leer('seguisb.ttf') ?? pw.Font.helveticaBold();
    final titulo = await leer('bahnschrift.ttf') ?? fuerte;
    return _cache = LetrasHoja(normal, fuerte, titulo);
  }
}

/// Arma el documento del cliente: una página (o ticket) por boleta.
Future<Uint8List> hojaCliente(
  List<ResumenCliente> resumenes,
  FormatoHoja formato,
) async {
  final l = await LetrasHoja.cargar();
  final doc = pw.Document(
    title: resumenes.length == 1
        ? 'Resumen boleta ${resumenes.first.boleta}'
        : 'Resúmenes para clientes',
    creator: 'Precinto',
  );
  final tema = pw.ThemeData.withFont(base: l.normal, bold: l.fuerte);
  for (final r in resumenes) {
    doc.addPage(
      pw.Page(
        pageFormat: formato.pagina,
        theme: tema,
        build: (_) => formato == FormatoHoja.a4 ? _a4(r, l) : _ticket(r, l),
      ),
    );
  }
  return doc.save();
}

pw.Widget _svg(String svg, LetrasHoja l, double ancho) => pw.SvgImage(
  svg: svg,
  width: ancho,
  height: ancho * DibujoCaja.alto / DibujoCaja.ancho,
  customFontLookup: (_, _, _) => l.titulo,
);

/// La firma hecha en pantalla o, si no hay, el espacio para firmar a mano.
pw.Widget _espacioFirma(
  Firma? f,
  double alto,
  String color,
  pw.Alignment donde,
) => pw.Container(
  height: alto,
  alignment: donde,
  child: f == null
      ? null
      : pw.SvgImage(
          svg: f.svg(color),
          height: alto - 2,
          width: (alto - 2) * Firma.ancho / Firma.alto,
        ),
);

const _logo =
    '<svg viewBox="0 0 34 36" width="34" height="36">'
    '<path d="M13 21C10 17 3 14 5 7C7 1 16 1 18 6C20 12 15 16 12 21M19 21C20 '
    '16 28 15 30 9" fill="none" stroke="COLOR" stroke-width="2.2"/>'
    '<rect x="3" y="19" width="26" height="15" rx="2.5" fill="COLOR"/>'
    '<path d="M8 23v7M12 23v7M15 23v7" stroke="#ffffff" stroke-width="1.6"/>'
    '<path d="M19 27l2.4 2.4l4 -5" fill="none" stroke="#ffffff" '
    'stroke-width="2"/></svg>';

pw.Widget _a4(ResumenCliente r, LetrasHoja l) {
  final d = DibujoCaja(r);
  const lado = 34.0;
  pw.Widget titulo(String t) => pw.Text(
    t,
    style: pw.TextStyle(font: l.titulo, fontSize: 14, color: _tinta),
  );
  pw.TextStyle suave([double t = 10.5]) =>
      pw.TextStyle(fontSize: t, color: _suave);
  // Con mucho que contar, el dibujo cede espacio: las observaciones y las
  // firmas nunca pueden quedar fuera de la hoja.
  int renglones(String t, int ancho) => (t.length / ancho).ceil();
  final texto =
      [
        for (var i = 0; i < r.puntos.length; i += 2)
          20.0 +
              13 *
                  [
                    for (final p in r.puntos.skip(i).take(2))
                      renglones(p.detalle, 42),
                  ].reduce((a, b) => a > b ? a : b),
      ].fold<double>(0, (s, x) => s + x) +
      (r.observaciones.isEmpty
          ? 0
          : 62 +
                r.observaciones.fold<double>(
                  0,
                  (s, o) => s + 15 * renglones(o, 88),
                )) +
      15 * (renglones(r.direccion, 88) - 1).clamp(0, 9);
  final ancho = (206 - (texto - 170).clamp(0, 400) / 1.25).clamp(0.0, 206.0);
  // Más chico ya no se entiende: mejor sin dibujo que sin firmas
  final conDibujo = ancho >= 105;
  pw.Widget figura(String svg, String pie) => pw.Column(
    children: [
      _svg(svg, l, ancho),
      pw.SizedBox(height: 4),
      pw.Text(pie, style: suave(10)),
    ],
  );
  pw.Widget punto(PuntoResumen p, int n) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _linea, width: .8)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 19,
          height: 19,
          alignment: pw.Alignment.center,
          decoration: const pw.BoxDecoration(
            color: _acento,
            shape: pw.BoxShape.circle,
          ),
          child: pw.Text(
            '$n',
            style: pw.TextStyle(
              font: l.titulo,
              fontSize: 11,
              color: PdfColors.white,
            ),
          ),
        ),
        pw.SizedBox(width: 9),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                p.titulo,
                style: pw.TextStyle(font: l.fuerte, fontSize: 11.5),
              ),
              pw.Text(p.detalle, style: suave()),
            ],
          ),
        ),
      ],
    ),
  );
  pw.Widget columnas(List<pw.Widget> hijos) => pw.Column(
    children: [
      for (var i = 0; i < hijos.length; i += 2)
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: hijos[i]),
            pw.SizedBox(width: 24),
            pw.Expanded(
              child: i + 1 < hijos.length ? hijos[i + 1] : pw.SizedBox(),
            ),
          ],
        ),
    ],
  );
  pw.Widget firma(String nombre, String cargo, Firma? f) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      _espacioFirma(f, 40, '#1f3a8a', pw.Alignment.bottomLeft),
      pw.Container(height: .8, color: _suave),
      pw.SizedBox(height: 3),
      if (nombre.isNotEmpty)
        pw.Text(nombre, style: pw.TextStyle(font: l.fuerte, fontSize: 11)),
      pw.Text(cargo, style: suave(10)),
    ],
  );

  return pw.DefaultTextStyle(
    style: const pw.TextStyle(color: _tinta, fontSize: 11.5),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          color: _crema,
          padding: const pw.EdgeInsets.fromLTRB(lado, 22, lado, 14),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  pw.SvgImage(
                    svg: _logo.replaceAll('COLOR', '#1b5a78'),
                    width: 20,
                    height: 21,
                  ),
                  pw.SizedBox(width: 6),
                  pw.Text(
                    'Precinto',
                    style: pw.TextStyle(font: l.titulo, fontSize: 13),
                  ),
                  pw.Spacer(),
                  pw.Text('Boleta ${r.boleta}', style: suave(11.5)),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                r.titulo,
                style: pw.TextStyle(font: l.titulo, fontSize: 24),
              ),
              pw.SizedBox(height: 4),
              if (r.direccion.isNotEmpty) pw.Text(r.direccion),
              pw.Text(
                'Suministro ${r.suministro} · ${r.fecha}',
                style: suave(11.5),
              ),
            ],
          ),
        ),
        if (conDibujo)
          pw.Container(
            color: _celeste,
            padding: const pw.EdgeInsets.symmetric(vertical: 13),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                figura(d.dentro(), 'Dentro de la caja'),
                pw.SizedBox(width: 10),
                figura(d.tapa(), 'La tapa'),
              ],
            ),
          ),
        pw.Expanded(
          child: pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(lado, 14, lado, 20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                titulo(r.realizado ? 'Lo que hicimos' : 'Qué pasó'),
                pw.SizedBox(height: 3),
                if (r.explicacion.isNotEmpty) pw.Text(r.explicacion),
                columnas([
                  for (var i = 0; i < r.puntos.length; i++)
                    punto(r.puntos[i], i + 1),
                ]),
                if (r.medidor.isNotEmpty || r.lecturas.isNotEmpty) ...[
                  pw.SizedBox(height: 12),
                  titulo('Tu medidor'),
                  if (r.medidor.isNotEmpty) pw.Text(r.medidor),
                  pw.SizedBox(height: 4),
                  columnas([
                    for (final x in r.lecturas)
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(x.etiqueta, style: suave()),
                          pw.Text(
                            x.valor,
                            style: pw.TextStyle(font: l.titulo, fontSize: 20),
                          ),
                        ],
                      ),
                  ]),
                ],
                if (r.observaciones.isNotEmpty)
                  pw.Container(
                    margin: const pw.EdgeInsets.only(top: 12),
                    padding: const pw.EdgeInsets.fromLTRB(12, 8, 12, 9),
                    color: _crema,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        titulo('Observación'),
                        for (final o in r.observaciones) pw.Text(o),
                        pw.Text(_reporte, style: suave()),
                      ],
                    ),
                  ),
                pw.Spacer(),
                columnas([
                  firma(r.atendio, 'Quien atendió', r.firmaCliente),
                  firma(r.tecnico, 'Técnico', r.firmaTecnico),
                ]),
                pw.SizedBox(height: 10),
                pw.Text(_aviso, style: suave(9.5)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

const _reporte = 'El técnico lo reporta a la oficina para su revisión.';

pw.Widget _ticket(ResumenCliente r, LetrasHoja l) {
  final d = DibujoCaja(r, enColor: false);
  pw.TextStyle t(double tam, [pw.Font? f]) =>
      pw.TextStyle(font: f ?? l.normal, fontSize: tam);
  pw.Widget raya() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 6),
    child: pw.Divider(
      height: 1,
      thickness: .8,
      borderStyle: pw.BorderStyle.dashed,
    ),
  );
  pw.Widget firma(String nombre, String cargo, Firma? f) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      _espacioFirma(f, 38, '#000000', pw.Alignment.bottomCenter),
      pw.Container(height: .8, color: PdfColors.black),
      pw.SizedBox(height: 2),
      pw.Text(
        nombre.isEmpty ? cargo : '$nombre · $cargo',
        textAlign: pw.TextAlign.center,
        style: t(8.5),
      ),
    ],
  );
  return pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.SvgImage(
            svg: _logo.replaceAll('COLOR', '#000000'),
            width: 16,
            height: 17,
          ),
          pw.SizedBox(width: 5),
          pw.Text('Precinto', style: t(12, l.titulo)),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Text(r.titulo, textAlign: pw.TextAlign.center, style: t(14, l.titulo)),
      pw.SizedBox(height: 4),
      pw.Text('Boleta ${r.boleta}', style: t(9.5, l.fuerte)),
      pw.Text('Suministro ${r.suministro}', style: t(9.5)),
      if (r.direccion.isNotEmpty) pw.Text(r.direccion, style: t(9.5)),
      pw.Text(r.fecha, style: t(9.5)),
      raya(),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          _svg(d.dentro(), l, 98),
          pw.SizedBox(width: 4),
          _svg(d.tapa(), l, 98),
        ],
      ),
      raya(),
      pw.Text(
        r.realizado ? 'Lo que hicimos' : 'Qué pasó',
        style: t(11, l.titulo),
      ),
      if (r.explicacion.isNotEmpty) pw.Text(r.explicacion, style: t(9.5)),
      for (var i = 0; i < r.puntos.length; i++)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 3),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 14,
                child: pw.Text('${i + 1}', style: t(9.5, l.fuerte)),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(r.puntos[i].titulo, style: t(9.5, l.fuerte)),
                    pw.Text(r.puntos[i].detalle, style: t(9)),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (r.medidor.isNotEmpty || r.lecturas.isNotEmpty) ...[
        raya(),
        pw.Text('Tu medidor', style: t(11, l.titulo)),
        if (r.medidor.isNotEmpty) pw.Text(r.medidor, style: t(9.5)),
        for (final x in r.lecturas) ...[
          pw.SizedBox(height: 2),
          pw.Text(x.etiqueta, style: t(9)),
          pw.Text(x.valor, style: t(13, l.titulo)),
        ],
      ],
      if (r.observaciones.isNotEmpty) ...[
        raya(),
        pw.Text('Observación', style: t(11, l.titulo)),
        for (final o in r.observaciones) pw.Text(o, style: t(9.5, l.fuerte)),
        pw.Text(_reporte, style: t(9)),
      ],
      firma(r.atendio, 'Quien atendió', r.firmaCliente),
      firma(r.tecnico, 'Técnico', r.firmaTecnico),
      raya(),
      pw.Text(_aviso, textAlign: pw.TextAlign.center, style: t(8)),
    ],
  );
}
