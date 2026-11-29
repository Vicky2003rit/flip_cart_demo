import 'package:flip_cart_demo/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/otp_verification_bloc.dart';
import '../bloc/otp_verification_event.dart';
import '../bloc/otp_verification_state.dart';

class OtpVerificationPage extends StatefulWidget {
  final String phoneNumber;

  const OtpVerificationPage({
    super.key,
    required this.phoneNumber,
  });

  @override
  State<OtpVerificationPage> createState() => _OtpVerificationPageState();
}

class _OtpVerificationPageState extends State<OtpVerificationPage> {
  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  @override
  void initState() {
    super.initState();

    // Tell the bloc which phone number we are verifying.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<OtpVerificationBloc>().add(
              OtpVerificationStartedEvent(widget.phoneNumber),
            );
      }
    });
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  // ── Rebuild OTP fields when bloc resets or clears OTP ────────
  void _syncControllers(String otp) {
    for (int i = 0; i < 6; i++) {
      final char = i < otp.length ? otp[i] : '';
      if (_controllers[i].text != char) {
        _controllers[i].text = char;
      }
    }
  }

  // ── Handle a single OTP box changing ─────────────────────────
  void _onOtpBoxChanged(int index, String value) {
    // Keep only the last character (handles paste).
    if (value.length > 1) {
      value = value.substring(value.length - 1);
    }

    // Rebuild the full OTP string.
    final buffer = List.filled(6, '');
    for (int i = 0; i < 6; i++) {
      buffer[i] = (i == index) ? value : _controllers[i].text;
    }

    final fullOtp = buffer.join();

    // Move focus forward if a digit was entered.
    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    }

    // Move focus back if a digit was deleted.
    if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    context.read<OtpVerificationBloc>().add(
          OtpChangedEvent(fullOtp),
        );
  }

  // ── Handle backspace in an empty box ─────────────────────────
  void _onOtpBoxSubmitted(int index) {
    if (index < 5) {
      _focusNodes[index + 1].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<OtpVerificationBloc, OtpVerificationState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        // ── Verified ───────────────────────────────────────────
        if (state.status == OtpVerificationStatus.verified) {
          debugPrint('OTP verified for: ${state.phoneNumber}');
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => const DashboardPage(),
            ),
          );


          // Temporary: show a snackbar for now.
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('OTP verified successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }

        // ── Resent ─────────────────────────────────────────────
        if (state.status == OtpVerificationStatus.otpResent) {
          _syncControllers('');
          _focusNodes[0].requestFocus();

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('New OTP sent. Check your phone.'),
            ),
          );
        }

        // ── Invalid ────────────────────────────────────────────
        if (state.status == OtpVerificationStatus.invalidOtp) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'Invalid OTP'),
              backgroundColor: Colors.red,
            ),
          );
        }

        // ── Failure ────────────────────────────────────────────
        if (state.status == OtpVerificationStatus.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage ?? 'Something went wrong'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              context.read<OtpVerificationBloc>().add(
                    const ResetOtpVerificationEvent(),
                  );
              Navigator.pop(context);
            },
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 22),

                // ── Icon ───────────────────────────────────────
                Container(
                  height: 64,
                  width: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1FF),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.lock_outline,
                    color: Color(0xFF2874F0),
                    size: 32,
                  ),
                ),

                const SizedBox(height: 28),

                // ── Title ───────────────────────────────────────
                const Text(
                  'Verify your number',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1D1D1D),
                  ),
                ),

                const SizedBox(height: 10),

                // ── Subtitle with phone number ──────────────────
                BlocBuilder<OtpVerificationBloc, OtpVerificationState>(
                  buildWhen: (p, c) => p.phoneNumber != c.phoneNumber,
                  builder: (context, state) {
                    return Text.rich(
                      TextSpan(
                        text: 'Enter the 6-digit code sent to ',
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.45,
                          color: Colors.grey.shade600,
                        ),
                        children: [
                          TextSpan(
                            text: state.phoneNumber.isEmpty
                                ? 'your number'
                                : state.phoneNumber,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1D1D1D),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 36),

                // ── 6 OTP boxes ─────────────────────────────────
                BlocBuilder<OtpVerificationBloc, OtpVerificationState>(
                  buildWhen: (p, c) =>
                      p.otp != c.otp ||
                      p.status != c.status ||
                      p.countdownSeconds != c.countdownSeconds,
                  builder: (context, state) {
                    // Sync controllers when bloc clears OTP (resend/reset).
                    _syncControllers(state.otp);

                    final isVerifying =
                        state.status == OtpVerificationStatus.verifying;

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 48,
                          height: 56,
                          child: TextField(
                            controller: _controllers[index],
                            focusNode: _focusNodes[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 1,
                            enabled: !isVerifying,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (value) =>
                                _onOtpBoxChanged(index, value),
                            onSubmitted: (_) => _onOtpBoxSubmitted(index),
                            decoration: InputDecoration(
                              counterText: '',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: state.status ==
                                          OtpVerificationStatus.invalidOtp
                                      ? Colors.red
                                      : Colors.grey.shade300,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: state.status ==
                                          OtpVerificationStatus.invalidOtp
                                      ? Colors.red
                                      : Colors.grey.shade300,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFF2874F0),
                                  width: 2,
                                ),
                              ),
                            ),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1D1D1D),
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),

                // ── Error text (inline) ─────────────────────────
                BlocBuilder<OtpVerificationBloc, OtpVerificationState>(
                  buildWhen: (p, c) => p.errorMessage != c.errorMessage,
                  builder: (context, state) {
                    if (state.errorMessage == null) {
                      return const SizedBox(height: 8);
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        state.errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 13,
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 28),

                // ── Verify button ───────────────────────────────
                BlocBuilder<OtpVerificationBloc, OtpVerificationState>(
                  buildWhen: (p, c) => p.otp != c.otp || p.status != c.status,
                  builder: (context, state) {
                    final isLoading =
                        state.status == OtpVerificationStatus.verifying;
                    final canVerify = state.isOtpComplete && !isLoading;

                    return SizedBox(
                      height: 52,
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: canVerify
                            ? () {
                                context.read<OtpVerificationBloc>().add(
                                      const VerifyOtpButtonPressedEvent(),
                                    );
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2874F0),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFFB7CDF7),
                          disabledForegroundColor: Colors.white70,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: isLoading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Verify OTP',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 20),

                // ── Resend OTP with countdown ───────────────────
                BlocBuilder<OtpVerificationBloc, OtpVerificationState>(
                  buildWhen: (p, c) =>
                      p.countdownSeconds != c.countdownSeconds ||
                      p.isTimerRunning != c.isTimerRunning ||
                      p.status != c.status,
                  builder: (context, state) {
                    final isResending =
                        state.status == OtpVerificationStatus.resendLoading;
                    final minutes = (state.countdownSeconds ~/ 60)
                        .toString()
                        .padLeft(2, '0');
                    final seconds = (state.countdownSeconds % 60)
                        .toString()
                        .padLeft(2, '0');

                    return Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            state.canResend
                                ? 'Did not receive the code? '
                                : 'Resend code in $minutes:$seconds',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          if (state.canResend)
                            TextButton(
                              onPressed: isResending
                                  ? null
                                  : () {
                                      context.read<OtpVerificationBloc>().add(
                                            const ResendOtpButtonPressedEvent(),
                                          );
                                    },
                              child: isResending
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text(
                                      'Resend OTP',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF2874F0),
                                      ),
                                    ),
                            ),
                        ],
                      ),
                    );
                  },
                ),

                const Spacer(),

                // ── Change number link ──────────────────────────
                Center(
                  child: TextButton(
                    onPressed: () {
                      context.read<OtpVerificationBloc>().add(
                            const ResetOtpVerificationEvent(),
                          );
                      Navigator.pop(context);
                    },
                    child: const Text(
                      'Change mobile number',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF2874F0),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
