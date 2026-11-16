import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

// ------------------------------------------------------------------ rute
class SoftRoute<T> extends PageRouteBuilder<T> {
  SoftRoute(Widget page)
      : super(
          pageBuilder: (_, __, ___) => page,
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 300),
          transitionsBuilder: (context, anim, secondary, child) {
            final curved = CurvedAnimation(
              parent: anim,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.05),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}

/// Layar penuh (menutupi bottom nav).
Future<T?> pushFull<T>(BuildContext c, Widget page) =>
    Navigator.of(c, rootNavigator: true).push(SoftRoute<T>(page));

/// Layar di dalam tab (bottom nav tetap terlihat).
Future<T?> pushTab<T>(BuildContext c, Widget page) =>
    Navigator.of(c).push(SoftRoute<T>(page));

List<BoxShadow> softShadow(BuildContext c) => c.isDark
    ? const []
    : [
        BoxShadow(
          color: const Color(0xFF1E293B).withOpacity(0.07),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];

// ------------------------------------------------------------------ animasi dasar
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.dy = 0.10});
  final Widget child;
  final int index;
  final double dy;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final Animation<double> _a =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _t;

  @override
  void initState() {
    super.initState();
    final ms = min(widget.index, 12) * 65;
    if (ms == 0) {
      _c.forward();
    } else {
      _t = Timer(Duration(milliseconds: ms), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _a,
      child: SlideTransition(
        position: Tween<Offset>(begin: Offset(0, widget.dy), end: Offset.zero)
            .animate(_a),
        child: widget.child,
      ),
    );
  }
}

class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.97});
  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class AnimatedCount extends StatelessWidget {
  const AnimatedCount({super.key, required this.value, required this.style});
  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(v.round().toString(), style: style),
    );
  }
}

// ------------------------------------------------------------------ kartu & tombol
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.radius = 22,
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.card,
        borderRadius: BorderRadius.circular(radius),
        border: context.isDark
            ? Border.all(color: context.border.withOpacity(0.55))
            : null,
        boxShadow: softShadow(context),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Pressable(onTap: onTap, scale: 0.98, child: box);
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.outlined = false,
    this.loading = false,
    this.height = 56,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final fg = outlined
        ? (enabled ? context.accent : context.muted)
        : Colors.white;
    final disabledFill =
        context.isDark ? const Color(0xFF1E5A54) : const Color(0xFF8ED9CC);
    return Pressable(
      onTap: enabled
          ? () {
              HapticFeedback.lightImpact();
              onPressed!();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: outlined
              ? null
              : LinearGradient(
                  colors: enabled
                      ? const [Color(0xFF12A594), AppColors.primaryDeep]
                      : [disabledFill, disabledFill],
                ),
          color: outlined ? context.card : null,
          borderRadius: BorderRadius.circular(18),
          border: outlined
              ? Border.all(
                  color: enabled ? AppColors.primary : context.border,
                  width: 2,
                )
              : null,
          boxShadow: (!outlined && enabled)
              ? [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.32),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: loading
              ? SizedBox(
                  key: const ValueKey('loading'),
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
                )
              : Row(
                  key: const ValueKey('label'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, color: fg, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: fg,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.label,
      {super.key, this.tone = Tone.indigo, this.icon, this.fontSize = 13});
  final String label;
  final Tone tone;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final t = toneOf(context, tone);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: t.bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: t.fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: t.fg,
                fontWeight: FontWeight.w700,
                fontSize: fontSize,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FilterChipPill extends StatelessWidget {
  const FilterChipPill(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final soft = toneOf(context, Tone.indigo);
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : soft.bg,
          borderRadius: BorderRadius.circular(99),
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 260),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: selected ? Colors.white : soft.fg,
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({super.key, required this.text, this.icon = Icons.notifications_none_rounded});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final fg = context.isDark ? const Color(0xFFA7EDE0) : AppColors.primaryDark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.softIndigo,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: fg,
                fontSize: 15.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      builder: (_, v, child) =>
          Transform.scale(
              scale: v,
              child: Opacity(opacity: v.clamp(0.0, 1.0).toDouble(), child: child)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: context.softIndigo,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 38, color: context.accent),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.muted, fontSize: 15, height: 1.4)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ input
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.obscure = false,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.readOnly = false,
    this.onChanged,
    this.errorText,
    this.letterSpacing,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.maxLines = 1,
    this.prefixIcon,
    this.textInputAction,
    this.onSubmitted,
  });
  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final bool obscure;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final double? letterSpacing;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final int maxLines;
  final IconData? prefixIcon;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hide = widget.obscure;

  OutlineInputBorder _b(Color c, [double w = 1.2]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: c, width: w),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(widget.label!,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
          ),
        TextField(
          controller: widget.controller,
          obscureText: _hide,
          keyboardType: widget.keyboardType,
          inputFormatters: widget.inputFormatters,
          maxLength: widget.maxLength,
          readOnly: widget.readOnly,
          onChanged: widget.onChanged,
          autofocus: widget.autofocus,
          maxLines: widget.maxLines,
          textCapitalization: widget.textCapitalization,
          textInputAction: widget.textInputAction,
          onSubmitted: widget.onSubmitted,
          cursorColor: AppColors.primary,
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w500,
            letterSpacing: widget.letterSpacing,
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: TextStyle(
              color: context.muted.withOpacity(0.75),
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
            ),
            filled: true,
            fillColor: context.card,
            counterText: '',
            errorText: widget.errorText,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(widget.prefixIcon, color: context.muted),
            suffixIcon: widget.obscure
                ? IconButton(
                    onPressed: () => setState(() => _hide = !_hide),
                    icon: Icon(
                      _hide
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: context.muted,
                    ),
                  )
                : null,
            border: _b(context.border),
            enabledBorder: _b(context.border),
            focusedBorder: _b(AppColors.primary, 1.8),
            errorBorder: _b(AppColors.danger),
            focusedErrorBorder: _b(AppColors.danger, 1.8),
          ),
        ),
      ],
    );
  }
}

/// Field palsu yang bisa diketuk (dropdown, tanggal, dll).
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.hint,
    required this.onTap,
    this.value,
    this.icon = Icons.expand_more_rounded,
  });
  final String label;
  final String hint;
  final String? value;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final has = value != null && value!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(label,
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
        ),
        Pressable(
          onTap: onTap,
          scale: 0.99,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.border, width: 1.2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    has ? value! : hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: has ? FontWeight.w600 : FontWeight.w400,
                      color: has ? context.ink : context.muted.withOpacity(0.75),
                    ),
                  ),
                ),
                Icon(icon, color: context.muted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class SegmentedToggle extends StatelessWidget {
  const SegmentedToggle(
      {super.key,
      required this.labels,
      required this.index,
      required this.onChanged,
      this.height = 58});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final w = (cons.maxWidth - 8) / labels.length;
      return Container(
        height: height,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: context.fill,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 340),
              curve: Curves.easeOutCubic,
              left: index * w,
              top: 0,
              bottom: 0,
              width: w,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF12A594), AppColors.primaryDeep],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  SizedBox(
                    width: w,
                    height: double.infinity,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i != index) HapticFeedback.selectionClick();
                        onChanged(i);
                      },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 240),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            color: i == index ? Colors.white : context.muted,
                          ),
                          child: Text(labels[i]),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

// ------------------------------------------------------------------ header
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.size = 52});
  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: context.card,
          shape: BoxShape.circle,
          border: context.isDark ? Border.all(color: context.border) : null,
          boxShadow: softShadow(context),
        ),
        child: Icon(icon, size: 28, color: context.ink),
      ),
    );
  }
}

class ScreenHeader extends StatelessWidget {
  const ScreenHeader(
      {super.key, required this.title, this.subtitle, this.onBack, this.trailing});
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onBack != null) ...[
          RoundIconButton(icon: Icons.chevron_left_rounded, onTap: onBack!),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: onBack != null ? 2 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 27, fontWeight: FontWeight.w800, height: 1.15)),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!,
                      style: TextStyle(
                          fontSize: 15.5, color: context.muted, height: 1.35)),
                ],
              ],
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/images/logo.png',
        width: size, height: size, fit: BoxFit.cover);
  }
}

class BellButton extends StatefulWidget {
  const BellButton({super.key, required this.unread, required this.onTap});
  final bool unread;
  final VoidCallback onTap;

  @override
  State<BellButton> createState() => _BellButtonState();
}

class _BellButtonState extends State<BellButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: widget.onTap,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: context.card,
                  shape: BoxShape.circle,
                  border: context.isDark ? Border.all(color: context.border) : null,
                  boxShadow: softShadow(context),
                ),
                child: Icon(Icons.notifications_none_rounded,
                    size: 27, color: context.ink),
              ),
            ),
            if (widget.unread)
              Positioned(
                top: 9,
                right: 11,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.85, end: 1.25).animate(
                      CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
                  child: Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      shape: BoxShape.circle,
                      border: Border.all(color: context.card, width: 2),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class HeaderBar extends StatelessWidget {
  const HeaderBar({super.key, required this.unread, required this.onBell});
  final bool unread;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const AppLogo(size: 50),
        const SizedBox(width: 12),
        const Expanded(
          child: Text('Teman Kelompok',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        ),
        BellButton(unread: unread, onTap: onBell),
      ],
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.color, this.height = 10});
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: Container(
        height: height,
        color: context.isDark ? const Color(0xFF123736) : const Color(0xFFD5F3EE),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: BoxDecoration(
                color: color ?? AppColors.primary,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ toast, dialog, sheet
void showToast(BuildContext context, String msg,
    {IconData icon = Icons.check_circle_rounded, bool error = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      backgroundColor: error ? AppColors.danger : const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      duration: const Duration(milliseconds: 2400),
      content: Row(
        children: [
          Icon(error ? Icons.error_outline_rounded : icon,
              color: Colors.white, size: 21),
          const SizedBox(width: 10),
          Expanded(
            child: Text(msg,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmDialog(BuildContext context,
    {required String title,
    required String message,
    required String confirmLabel,
    bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(message, style: TextStyle(color: ctx.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('Batal',
              style: TextStyle(color: ctx.muted, fontWeight: FontWeight.w700)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel,
              style: TextStyle(
                  color: danger ? AppColors.danger : AppColors.primary,
                  fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
  return r ?? false;
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: EdgeInsets.fromLTRB(22, 12, 22, 24 + mq.padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: context.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Flexible(child: SingleChildScrollView(child: child)),
          ],
        ),
      ),
    );
  }
}

Future<T?> showAppSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SheetFrame(child: child),
  );
}

Future<String?> showInputSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required String label,
  required String hint,
  required String button,
  String initial = '',
  TextCapitalization caps = TextCapitalization.words,
}) {
  return showAppSheet<String>(
    context,
    _InputSheet(
      title: title,
      subtitle: subtitle,
      label: label,
      hint: hint,
      button: button,
      initial: initial,
      caps: caps,
    ),
  );
}

class _InputSheet extends StatefulWidget {
  const _InputSheet({
    required this.title,
    required this.subtitle,
    required this.label,
    required this.hint,
    required this.button,
    required this.initial,
    required this.caps,
  });
  final String title;
  final String? subtitle;
  final String label;
  final String hint;
  final String button;
  final String initial;
  final TextCapitalization caps;

  @override
  State<_InputSheet> createState() => _InputSheetState();
}

class _InputSheetState extends State<_InputSheet> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    if (v.isEmpty) return;
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 4),
          Text(widget.subtitle!, style: TextStyle(color: context.muted)),
        ],
        const SizedBox(height: 18),
        AppTextField(
          label: widget.label,
          hint: widget.hint,
          controller: _c,
          autofocus: true,
          textCapitalization: widget.caps,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: widget.button, onPressed: _submit),
      ],
    );
  }
}

class PickOption {
  const PickOption(this.id, this.label, [this.sub]);
  final String id;
  final String label;
  final String? sub;
}

Future<String?> showPicker(BuildContext context,
    {required String title,
    required List<PickOption> options,
    String? selected}) {
  return showAppSheet<String>(
    context,
    _PickerBody(title: title, options: options, selected: selected),
  );
}

class _PickerBody extends StatelessWidget {
  const _PickerBody(
      {required this.title, required this.options, required this.selected});
  final String title;
  final List<PickOption> options;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Pressable(
              onTap: () => Navigator.of(context).pop(o.id),
              scale: 0.98,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: o.id == selected ? context.softIndigo : context.bg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: o.id == selected ? AppColors.primary : context.border,
                    width: o.id == selected ? 1.8 : 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.label,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16)),
                          if (o.sub != null)
                            Text(o.sub!,
                                style: TextStyle(color: context.muted, fontSize: 14)),
                        ],
                      ),
                    ),
                    if (o.id == selected)
                      const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

Future<DateTime?> pickDateTime(
    BuildContext context, DateTime initial, DateTime first) async {
  final firstDay = DateTime(first.year, first.month, first.day);
  final init = initial.isBefore(firstDay) ? firstDay : initial;
  final d = await showDatePicker(
    context: context,
    initialDate: init,
    firstDate: firstDay,
    lastDate: firstDay.add(const Duration(days: 400)),
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(init),
  );
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}
