import 'package:multicast_dns/multicast_dns.dart';
import 'package:sms_gateway_protocol/sms_gateway_protocol.dart';

class DiscoveredGateway {
  final String name;
  final String host;
  final int port;

  const DiscoveredGateway({
    required this.name,
    required this.host,
    required this.port,
  });

  @override
  String toString() => 'DiscoveredGateway($name @ $host:$port)';
}

class GatewayDiscovery {
  static Future<List<DiscoveredGateway>> discover({
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final results = <DiscoveredGateway>[];
    final client = MDnsClient();

    try {
      await client.start();

      await for (final ptr in client
          .lookup<PtrResourceRecord>(
            ResourceRecordQuery.serverPointer(ApiPaths.mdnsServiceType),
          )
          .timeout(timeout, onTimeout: (sink) => sink.close())) {
        await for (final srv in client.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(ptr.domainName),
        )) {
          await for (final ip in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(srv.target),
          )) {
            results.add(DiscoveredGateway(
              name: ptr.domainName,
              host: ip.address.address,
              port: srv.port,
            ));
            break;
          }
          break;
        }
      }
    } catch (_) {
      // Network errors during discovery are non-fatal
    } finally {
      client.stop();
    }

    return results;
  }
}
