import 'package:flutter/services.dart';

/// Formateador para códigos de invitación de Tandea (`XXX-XXXXXX`):
/// - Convierte automáticamente a mayúsculas y descarta caracteres no alfanuméricos.
/// - Inserta el guión automáticamente al escribir el 3er carácter (p. ej. `TND` -> `TND-`).
/// - Permite borrar el guión con Backspace sin quedar atrapado.
/// - Limita a [maxAlfanumericos] caracteres alfanuméricos (por defecto 9 -> 10 con guión).
class InviteCodeTextFormatter extends TextInputFormatter {
  final int prefixLength;
  final int maxAlfanumericos;

  const InviteCodeTextFormatter({
    this.prefixLength = 3,
    this.maxAlfanumericos = 9,
  });

  /// Formatea un código ya existente (por ejemplo al pegarlo o recibirlo por deep link).
  static String formatear(
    String texto, {
    int prefixLength = 3,
    int maxAlfanumericos = 9,
    bool agregarGuionEnExacto = false,
  }) {
    var limpio = texto.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (limpio.length > maxAlfanumericos) {
      limpio = limpio.substring(0, maxAlfanumericos);
    }
    if (limpio.length > prefixLength) {
      return '${limpio.substring(0, prefixLength)}-${limpio.substring(prefixLength)}';
    }
    if (agregarGuionEnExacto && limpio.length == prefixLength) {
      return '$limpio-';
    }
    return limpio;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final estaBorrando = newValue.text.length < oldValue.text.length;
    final formateado = formatear(
      newValue.text,
      prefixLength: prefixLength,
      maxAlfanumericos: maxAlfanumericos,
      agregarGuionEnExacto: !estaBorrando,
    );

    return TextEditingValue(
      text: formateado,
      selection: TextSelection.collapsed(offset: formateado.length),
    );
  }
}
