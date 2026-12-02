import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PinInputField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final bool isPassword;
  final bool enabled;

  const PinInputField({
    super.key,
    required this.controller,
    required this.label,
    this.isPassword = false,
    this.enabled = true,
  });

  @override
  State<PinInputField> createState() => _PinInputFieldState();
}

class _PinInputFieldState extends State<PinInputField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _obscureText,
      keyboardType: widget.isPassword
          ? TextInputType.visiblePassword
          : TextInputType.number,

      enableSuggestions: false,
      autocorrect: false,
      inputFormatters: widget.isPassword
          ? null
          : [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],

      style: const TextStyle(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: const TextStyle(color: Color(0xFFB7BBD1)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        prefixIcon: Icon(
          widget.isPassword ? Icons.key_rounded : Icons.lock_outline_rounded,
          color: const Color(0xFFBBA1FF),
        ),
        suffixIcon: IconButton(
          onPressed: widget.enabled
              ? () {
                  setState(() {
                    _obscureText = !_obscureText;
                  });
                }
              : null,
          tooltip: _obscureText ? 'Show' : 'Hide',
          icon: Icon(
            _obscureText
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: Colors.white54,
          ),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.15)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF9475FF), width: 1.5),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'This field is required.';
        }

        if (!widget.isPassword && !RegExp(r'^[0-9]{6}$').hasMatch(value)) {
          return 'Enter a 6-digit PIN.';
        }

        return null;
      },
    );
  }
}
