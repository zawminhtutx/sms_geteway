abstract final class ApiPaths {
  static const int defaultPort = 7337;
  static const String mdnsServiceType = '_smsgateway._tcp';

  static const String health = '/api/v1/health';
  static const String sims = '/api/v1/sims';
  static const String smsSend = '/api/v1/sms/send';
  static const String smsInbound = '/api/v1/sms/inbound';
}
