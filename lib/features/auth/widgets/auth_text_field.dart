import 'package:finetech_app/core/widgets/custom_text_field.dart';

class AuthTextField extends CustomTextField {
  const AuthTextField({
    super.key,
    required super.controller,
    required super.label,
    required super.icon,
    super.obscureText,
    super.keyboardType,
    super.validator,
  });
}
