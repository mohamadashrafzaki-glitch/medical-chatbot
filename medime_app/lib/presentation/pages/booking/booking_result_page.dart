import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/color_extensions.dart';

enum BookingResultType { success, slotConflict, error }

class BookingResultPage extends StatelessWidget {
  final BookingResultType result;
  final String? confirmationId;
  final String? doctorName;
  final String? date;
  final String? time;
  final String? errorMessage;

  const BookingResultPage({
    super.key,
    required this.result,
    this.confirmationId,
    this.doctorName,
    this.date,
    this.time,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appCanvas,
      appBar: AppBar(
        backgroundColor: context.appSurface,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: Text(
          result == BookingResultType.success ? 'Booking Confirmed' : 'Booking Failed',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: switch (result) {
        BookingResultType.success => _SuccessView(
            confirmationId: confirmationId ?? '',
            doctorName: doctorName ?? '',
            date: date ?? '',
            time: time ?? '',
          ),
        BookingResultType.slotConflict => const _ConflictView(),
        BookingResultType.error => _ErrorView(message: errorMessage ?? 'Something went wrong.'),
      },
    );
  }
}

class _SuccessView extends StatelessWidget {
  final String confirmationId;
  final String doctorName;
  final String date;
  final String time;

  const _SuccessView({
    required this.confirmationId,
    required this.doctorName,
    required this.date,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle_rounded, size: 56, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Appointment Booked!',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: context.appOnSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You\'ll receive a reminder before your visit.',
              style: TextStyle(fontSize: 14, color: context.appOnSurfaceMuted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.appSurfaceRaised,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.appBorderDim),
              ),
              child: Column(
                children: [
                  _DetailRow(label: 'Confirmation', value: '#${confirmationId.length > 8 ? confirmationId.substring(0, 8).toUpperCase() : confirmationId.toUpperCase()}'),
                  _DetailRow(label: 'Doctor', value: doctorName),
                  _DetailRow(label: 'Date', value: date),
                  _DetailRow(label: 'Time', value: time, isLast: true),
                ],
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => context.go('/schedule'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('View My Schedule', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.go('/'),
              child: Text('Back to Home', style: TextStyle(color: context.appOnSurfaceMuted, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConflictView extends StatefulWidget {
  const _ConflictView();

  @override
  State<_ConflictView> createState() => _ConflictViewState();
}

class _ConflictViewState extends State<_ConflictView> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.event_busy_rounded, size: 52, color: Color(0xFFF59E0B)),
                ),
                const SizedBox(height: 24),
                Text(
                  'Slot Already Taken',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: context.appOnSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Someone just booked that time slot. Please select a different time.',
                  style: TextStyle(fontSize: 14, color: context.appOnSurfaceMuted, height: 1.5),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => context.pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Choose Another Time', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  const _ErrorView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline_rounded, size: 52, color: Colors.redAccent),
            ),
            const SizedBox(height: 24),
            Text(
              'Booking Failed',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: context.appOnSurface),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(fontSize: 14, color: context.appOnSurfaceMuted, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => context.pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Try Again', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isLast;

  const _DetailRow({required this.label, required this.value, this.isLast = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(fontSize: 13, color: context.appOnSurfaceMuted)),
              Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.appOnSurface)),
            ],
          ),
        ),
        if (!isLast) Divider(height: 1, color: context.appBorderDim),
      ],
    );
  }
}
