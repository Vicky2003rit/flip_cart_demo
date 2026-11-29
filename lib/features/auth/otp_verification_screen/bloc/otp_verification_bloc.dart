import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flip_cart_demo/features/auth/otp_verification_screen/bloc/otp_verification_event.dart';
import 'package:flip_cart_demo/features/auth/otp_verification_screen/bloc/otp_verification_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class OtpVerificationBloc
    extends Bloc<OtpVerificationEvent, OtpVerificationState> {
  Timer? _countdownTimer;
  String? _verificationId;
  int? _resendToken;

  OtpVerificationBloc() : super(const OtpVerificationState()) {
    on<OtpVerificationStartedEvent>(_onStarted);
    on<OtpChangedEvent>(_onOtpChanged);
    on<VerifyOtpButtonPressedEvent>(_onVerifyOtpPressed);
    on<ResendOtpButtonPressedEvent>(_onResendOtpPressed);
    on<ResetOtpVerificationEvent>(_onReset);

    // ✅ Internal events from Firebase callbacks
    on<OtpCodeSentEvent>(_onCodeSent);
    on<OtpVerificationFailedEvent>(_onVerificationFailed);
    on<OtpAutoVerifiedEvent>(_onAutoVerified);
  }

  Future<void> _onStarted(
    OtpVerificationStartedEvent event,
    Emitter<OtpVerificationState> emit,
  ) async {
    _cancelCountdown();

    emit(
      OtpVerificationState(
        phoneNumber: event.phoneNumber,
        countdownSeconds: 30,
        isTimerRunning: true,
      ),
    );

    _startCountdown();

    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: event.phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          await FirebaseAuth.instance.signInWithCredential(credential);
          add(const OtpAutoVerifiedEvent());
        } catch (e) {
          add(OtpVerificationFailedEvent('Auto-verification failed'));
        }
      },
      // codeSent: (String verificationId, int? resendToken) {
      //   add(OtpCodeSentEvent(verificationId));
      // },
      codeSent: (String verificationId, int? resendToken) {
        _resendToken = resendToken;
        add(OtpCodeSentEvent(verificationId));
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        add(OtpCodeSentEvent(verificationId));
      },
      verificationFailed: (FirebaseAuthException e) {
        add(OtpVerificationFailedEvent(
          e.message ?? 'Failed to send OTP',
        ));
      },
    );
  }

  // // ── OTP digit changed ────────────────────────────────────────
  void _onOtpChanged(
    OtpChangedEvent event,
    Emitter<OtpVerificationState> emit,
  ) {
    final cleaned = event.otp.replaceAll(RegExp(r'[^0-9]'), '');

    final limited = cleaned.length >= 6 ? cleaned.substring(0, 6) : cleaned;

    emit(
      state.copyWith(
        otp: limited,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _onVerifyOtpPressed(
    VerifyOtpButtonPressedEvent event,
    Emitter<OtpVerificationState> emit,
  ) async {
    if (!state.isOtpComplete) {
      emit(
        state.copyWith(
          status: OtpVerificationStatus.invalidOtp,
          errorMessage: 'Please enter all 6 digits',
        ),
      );
      return;
    }

    if (_verificationId == null) {
      emit(
        state.copyWith(
          status: OtpVerificationStatus.failure,
          errorMessage: 'OTP not sent yet. Please wait and try again.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: OtpVerificationStatus.verifying,
        clearErrorMessage: true,
      ),
    );

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: state.otp,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);
      await _saveRegisteredPhone();

      emit(
        state.copyWith(
          status: OtpVerificationStatus.verified,
          clearErrorMessage: true,
        ),
      );
    } on FirebaseAuthException {
      emit(
        state.copyWith(
          status: OtpVerificationStatus.failure,
          errorMessage: 'Invalid OTP. Please try again.',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: OtpVerificationStatus.failure,
          errorMessage: 'Something went wrong. Try again.',
        ),
      );
    }
  }

  // ── Resend OTP ───────────────────────────────────────────────
  Future<void> _onResendOtpPressed(
    ResendOtpButtonPressedEvent event,
    Emitter<OtpVerificationState> emit,
  ) async {
    if (!state.canResend) return;

    emit(
      state.copyWith(
        status: OtpVerificationStatus.resendLoading,
        clearErrorMessage: true,
      ),
    );

    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: state.phoneNumber,
      forceResendingToken: _resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          await FirebaseAuth.instance.signInWithCredential(credential);
          add(const OtpAutoVerifiedEvent());
        } catch (e) {
          add(OtpVerificationFailedEvent('Auto-verification failed'));
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        _resendToken = resendToken;
        add(OtpCodeSentEvent(verificationId));
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        add(OtpCodeSentEvent(verificationId));
      },
      verificationFailed: (FirebaseAuthException e) {
        add(OtpVerificationFailedEvent(e.message ?? 'Failed to resend OTP'));
      },
    );

    // Clear OTP and restart countdown.
    emit(
      state.copyWith(
        status: OtpVerificationStatus.otpResent,
        otp: '',
        countdownSeconds: 30,
        isTimerRunning: true,
        clearErrorMessage: true,
      ),
    );

    _startCountdown();
  }

  // ── Reset (user goes back) ───────────────────────────────────
  void _onReset(
    ResetOtpVerificationEvent event,
    Emitter<OtpVerificationState> emit,
  ) {
    _cancelCountdown();
    emit(const OtpVerificationState());
  }

  // ── Countdown helpers ────────────────────────────────────────
  void _startCountdown() {
    _cancelCountdown();

    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (state.countdownSeconds > 0) {
          emit(
            state.copyWith(
              countdownSeconds: state.countdownSeconds - 1,
            ),
          );
        } else {
          timer.cancel();
          emit(
            state.copyWith(
              isTimerRunning: false,
            ),
          );
        }
      },
    );
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  Future<void> close() {
    _cancelCountdown();
    return super.close();
  }

  void _onCodeSent(
    OtpCodeSentEvent event,
    Emitter<OtpVerificationState> emit,
  ) {
    _verificationId = event.verificationId;
    debugPrint('OTP code sent. verificationId: ${event.verificationId}');
  }

  void _onVerificationFailed(
    OtpVerificationFailedEvent event,
    Emitter<OtpVerificationState> emit,
  ) {
    emit(
      state.copyWith(
        status: OtpVerificationStatus.failure,
        errorMessage: event.message,
      ),
    );
  }

  Future<void> _onAutoVerified(
    OtpAutoVerifiedEvent event,
    Emitter<OtpVerificationState> emit,
  ) async {
    await _saveRegisteredPhone();
    emit(
      state.copyWith(
        status: OtpVerificationStatus.verified,
        clearErrorMessage: true,
      ),
    );
  }

  Future<void> _saveRegisteredPhone() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.phoneNumber == null) return;

    await FirebaseFirestore.instance
        .collection('registeredPhones')
        .doc(user.phoneNumber)
        .set({
      'uid': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
