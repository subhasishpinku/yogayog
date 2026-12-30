class ApiEndpoints {
  // ================= AUTH =================
  static const String authSendOtp = "auth/send-otp";
  static const String authVerifyOtp = "auth/verify-otp";
  static const String authRegisterCustomer = "auth/register-customer";
  static const String mailSendOtp = "mail/send-otp";
  static const String mailVerifyOtp = "mail/verify-otp";
  static const String authLogout = "logout";
  static const String profile = "profile";
  static const String updateProfile = "update-profile";
  static const String staticServices = "static-services";
  static const String homeScreenMiddleBanners = "home-screen-middle-banners";
  static const String trackOrder = "track-order";
  static const String customerWalletLedger = "customer-wallet-ledger";
  static const String customerWalletPay = "customer-wallet-pay";
  static const String rechargeWallet = "recharge-wallet";
  static const String bookings = "bookings";
  static const String locations = "locations";
  static const String rates = "rates";
  static const String createOrder = "order/create";
  static const String createPayment = "payment/create";
  static const String verifyPan = "kyc/verify-pan";
  static const String verifyAadhar = "kyc/verify-aadhar";
  static const String verifyVoter = "kyc/verify-voter";
  static const String uploadKycDocument = "kyc/documents";
  static const String uploadShipmentDocument = "upload-document";
  static const String createPostpaidOrder = "order/create-postpaid";
  static const String pickupLocation = "locations/pickup";
  static const String dropLocation = "locations/drop";

  static const String nearbyBranches = "nearby-branches";
  static const String cutoffTimes = "cutoff-times";
  static const String contacts = "contacts";
  static const String pincodeServiceability = "check/pincode-serviceability";
  static const String termsAndConditions = "terms-and-conditions";
  static const String invoices = "orders/invoices";
  static const String sendIssue = "order/send-issue";
  static const String getIssues = "order/get-issues";
  static const String createTicket = "ticket/create";
  static const String ticketList = "ticket/list";
  static String ticketDetails(int ticketId) => 'ticket/details/$ticketId';
  static const String reschedulePickup = "order/reschedule-pickup";
  static String invoiceDownload(int orderId) => 'orders/$orderId/invoice/download';

  static String cutoffTime(int serviceId) => '$cutoffTimes/$serviceId';
}
