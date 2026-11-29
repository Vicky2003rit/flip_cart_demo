import 'package:equatable/equatable.dart';

enum OtpVerificationStatus {
  initial,
  invalidOtp,
  verifying,
  verified,
  resendLoading,
  otpResent,
  failure,
}

class OtpVerificationState extends Equatable {
  final String phoneNumber;
  final String otp;
  final OtpVerificationStatus status;
  final String? errorMessage;
  final int countdownSeconds;
  final bool isTimerRunning;
  final bool profileExists;

  const OtpVerificationState(
      {this.phoneNumber = '',
      this.otp = '',
      this.status = OtpVerificationStatus.initial,
      this.errorMessage,
      this.countdownSeconds = 30,
      this.isTimerRunning = false,
      this.profileExists = false});

  bool get isOtpComplete {
    return otp.length == 6 && otp.replaceAll(' ', '').isNotEmpty;
  }

  bool get canResend {
    return countdownSeconds == 0 && !isTimerRunning;
  }

  OtpVerificationState copyWith(
      {String? phoneNumber,
      String? otp,
      OtpVerificationStatus? status,
      String? errorMessage,
      int? countdownSeconds,
      bool? isTimerRunning,
      bool clearErrorMessage = false,
      bool? profileExists}) {
    return OtpVerificationState(
        phoneNumber: phoneNumber ?? this.phoneNumber,
        otp: otp ?? this.otp,
        status: status ?? this.status,
        errorMessage:
            clearErrorMessage ? null : errorMessage ?? this.errorMessage,
        countdownSeconds: countdownSeconds ?? this.countdownSeconds,
        isTimerRunning: isTimerRunning ?? this.isTimerRunning,
        profileExists: profileExists ?? this.profileExists);
  }

  @override
  List<Object?> get props => [
        phoneNumber,
        otp,
        status,
        errorMessage,
        countdownSeconds,
        isTimerRunning,
        profileExists
      ];
}
