import "dart:typed_data";

import "package:cw_bitcoin/payjoin/mailroom_manager.dart";
import "package:cw_bitcoin/payjoin/payjoin_session_errors.dart";
import "package:cw_bitcoin/payjoin/post_via_relay.dart";
import "package:cw_bitcoin/payjoin/relay_response.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_test/flutter_test.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";
import "package:payjoin/payjoin.dart" as pj;

class _UnusedClientResponse implements pj.ClientResponse {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError("The OHTTP context is not used by this test");
}

void main() {
  test("accepts a proposal after the directory's 30-second hold", () {
    fakeAsync((async) {
      const directoryHold = Duration(milliseconds: 30100);
      var requests = 0;
      PayjoinRelayResponse? response;
      final client = MockClient((request) async {
        requests++;
        await Future<void>.delayed(directoryHold);
        return http.Response.bytes(const [1], 200);
      });

      postViaRelay(
        client: client,
        mailroomManager: MailroomManager(
          relayUrls: const ["http://relay.example"],
          directoryUrls: const ["https://directory.example"],
        ),
        directory: "https://directory.example/mailbox",
        buildRequest: (relay) => (
          request: pj.Request(
            url: relay,
            contentType: "application/octet-stream",
            body: Uint8List(0),
          ),
          ohttpCtx: _UnusedClientResponse(),
        ),
        deadline: DateTime.now().add(const Duration(minutes: 2)),
        isCancelled: () => false,
        cancelledError: const PayjoinSessionError("cancelled"),
        expiredError: const PayjoinSessionError("expired"),
        logTag: "test",
      ).then((value) => response = value);

      async.elapse(directoryHold);

      expect(response, isNotNull, reason: "the first request must still be open");
      expect(requests, 1);
    });
  });
}
