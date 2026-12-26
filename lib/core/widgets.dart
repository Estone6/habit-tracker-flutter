import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

/// Shrinks a touch while pressed. Used for everything tappable.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.selected,
    this.scale = .97,
  });
  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  final bool? selected;

  /// Small round buttons need more, or it can't be seen.
  final double scale;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  /// The touch already answered by a button inside this one.
  static int? _claimed;
  int? _touch;
  Offset _at = Offset.zero;

  // Answers the finger landing, not the finished tap, which comes too late to
  // see when you tap quickly.
  void _down(PointerDownEvent e) {
    if (widget.onTap == null || _claimed == e.pointer) return;
    _claimed = e.pointer;
    _at = e.position;
    setState(() => _touch = e.pointer);
  }

  void _up(PointerEvent e) {
    if (e.pointer == _touch) setState(() => _touch = null);
  }

  void _move(PointerMoveEvent e) {
    // It turned into a scroll or a swipe.
    if ((e.position - _at).distance > kTouchSlop) _up(e);
  }

  @override
  Widget build(BuildContext context) {
    final down = _touch != null, still = calm(context);
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      label: widget.label,
      selected: widget.selected,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedOpacity(
            opacity: down && still ? .6 : 1,
            duration: M.quick,
            child: AnimatedScale(
              scale: down && !still ? widget.scale : 1,
              duration: Duration(milliseconds: down ? 100 : 160),
              curve: M.out,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class PillButton extends StatelessWidget {
  const PillButton(this.text, {super.key, this.onTap, this.dark = false});
  final String text;
  final VoidCallback? onTap;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Press(
      onTap: onTap,
      label: text,
      child: AnimatedContainer(
        duration: M.quick,
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: !on ? C.line : (dark ? C.ink : C.lime),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: !on ? C.grey : (dark ? Colors.white : C.ink),
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      boxShadow: softShadow,
    ),
    child: child,
  );
}

class Field extends StatelessWidget {
  const Field(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.error,
    this.type,
    this.action,
    this.onChanged,
    this.onSubmitted,
    this.autofill,
    this.maxLength,
  });
  final String label;
  final TextEditingController controller;
  final String? hint, error;
  final TextInputType? type;
  final TextInputAction? action;
  final ValueChanged<String>? onChanged, onSubmitted;
  final Iterable<String>? autofill;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: c, width: w),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: T.small.copyWith(color: C.ink)),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          keyboardType: type,
          textInputAction: action,
          autofillHints: autofill,
          maxLength: maxLength,
          textCapitalization: type == TextInputType.emailAddress
              ? TextCapitalization.none
              : TextCapitalization.sentences,
          autocorrect: false,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: const TextStyle(fontSize: 17, color: C.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: C.grey),
            errorText: error,
            counterText: '',
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 17,
            ),
            enabledBorder: border(C.line),
            focusedBorder: border(C.ink, 1.5),
            errorBorder: border(C.red),
            focusedErrorBorder: border(C.red, 1.5),
          ),
        ),
      ],
    );
  }
}

/// Rounded bottom sheet that moves with the keyboard.
Future<R?> showSheet<R>(BuildContext context, Widget child) =>
    showModalBottomSheet<R>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      // Fast at the start both ways, and quicker to leave than to arrive.
      sheetAnimationStyle: calm(context)
          ? AnimationStyle.noAnimation
          : AnimationStyle(
              duration: const Duration(milliseconds: 420),
              reverseDuration: const Duration(milliseconds: 240),
              curve: M.sheet,
              reverseCurve: M.sheet.flipped,
            ),
      constraints: const BoxConstraints(maxWidth: 520),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: child,
          ),
        ),
      ),
    );

/// A habit's icon on its colour. Scales cleanly, so it can fly between screens.
class EmojiDisc extends StatelessWidget {
  const EmojiDisc(this.emoji, this.color, {super.key, this.size = 48});
  final String emoji;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: FittedBox(
      child: Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: Color.lerp(Colors.white, color, .2),
          shape: BoxShape.circle,
        ),
        // Keeps the text style while it flies between screens.
        child: Material(
          type: MaterialType.transparency,
          child: Center(child: Emoji(emoji, 54)),
        ),
      ),
    ),
  );
}

/// An emoji centred on its box, drawn at any size without clipping.
class Emoji extends StatelessWidget {
  const Emoji(this.char, this.size, {super.key});
  final String char;
  final double size;
  @override
  Widget build(BuildContext context) => OverflowBox(
    minWidth: 0,
    minHeight: 0,
    maxWidth: double.infinity,
    maxHeight: double.infinity,
    child: Transform.translate(
      offset: Offset(0, size * .05), // optical centring
      child: Text(
        char,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: size,
          height: 1.15,
          color: Colors.black,
          fontFamilyFallback: const ['Apple Color Emoji', 'Noto Color Emoji'],
        ),
      ),
    ),
  );
}
