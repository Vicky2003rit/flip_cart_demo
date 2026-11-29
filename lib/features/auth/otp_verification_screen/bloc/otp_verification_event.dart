import 'package:equatable/equatable.dart';

abstract class OtpVerificationEvent extends Equatable {
  const OtpVerificationEvent();

  @override
  List<Object?> get props => [];
}

class OtpVerificationStartedEvent extends OtpVerificationEvent {
  final String phoneNumber;

  const OtpVerificationStartedEvent(this.phoneNumber);

  @override
  List<Object?> get props => [phoneNumber];
}

class OtpChangedEvent extends OtpVerificationEvent {
  final String otp;

  const OtpChangedEvent(this.otp);

  @override
  List<Object?> get props => [otp];
}

/// Called when the user taps "Verify OTP".
class VerifyOtpButtonPressedEvent extends OtpVerificationEvent {
  const VerifyOtpButtonPressedEvent();
}

/// Called when the user taps "Resend OTP".
class ResendOtpButtonPressedEvent extends OtpVerificationEvent {
  const ResendOtpButtonPressedEvent();
}

/// Called when the user goes back from this page.
/// Resets all state so the next visit starts fresh.
class ResetOtpVerificationEvent extends OtpVerificationEvent {
  const ResetOtpVerificationEvent();
}

/// Fired when Firebase's verifyPhoneNumber reports that an OTP was sent.
class OtpCodeSentEvent extends OtpVerificationEvent {
  final String verificationId;

  const OtpCodeSentEvent(this.verificationId);

  @override
  List<Object?> get props => [verificationId];
}

/// Fired when Firebase's verifyPhoneNumber reports a failure.
class OtpVerificationFailedEvent extends OtpVerificationEvent {
  final String message;

  const OtpVerificationFailedEvent(this.message);

  @override
  List<Object?> get props => [message];
}

/// Fired when Firebase's verificationCompleted callback is triggered
/// (auto-verification on Android/iOS).
class OtpAutoVerifiedEvent extends OtpVerificationEvent {
  const OtpAutoVerifiedEvent();
}
