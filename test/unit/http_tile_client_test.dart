// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/exceptions/cime_exception.dart';

final class _FakeTileHttpClient extends http.BaseClient {
  int sendCount = 0;
  final List<String> startedUrls = <String>[];
  final Map<String, Completer<http.StreamedResponse>> _pending =
      <String, Completer<http.StreamedResponse>>{};
  final Set<String> abortedUrls = <String>{};

  void completeUrl(String url, List<int> bytes, {int statusCode = 200}) {
    final completer = _pending.remove(url);
    if (completer != null && !completer.isCompleted) {
      completer.complete(
        http.StreamedResponse(
          Stream<List<int>>.value(bytes),
          statusCode,
        ),
      );
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    sendCount++;
    final url = request.url.toString();
    startedUrls.add(url);
    final completer = Completer<http.StreamedResponse>();
    _pending[url] = completer;

    if (request is http.AbortableRequest) {
      request.abortTrigger?.then((_) {
        abortedUrls.add(url);
        if (!completer.isCompleted) {
          completer.completeError(http.RequestAbortedException(request.url));
        }
      });
    }
    return completer.future;
  }
}

void main() {
  group('HttpTileClient', () {
    test('déduplique les requêtes en vol et survit à l’annulation d’un seul appelant',
        () async {
      final fake = _FakeTileHttpClient();
      final client = HttpTileClient(client: fake);
      const url = 'https://data.geopf.fr/wmts?TILECOL=1&TILEROW=1';

      final cancel1 = Completer<void>();
      final cancel2 = Completer<void>();

      final f1 = client.fetchTileBytes(url, cancelLoading: cancel1.future);
      final f2 = client.fetchTileBytes(url, cancelLoading: cancel2.future);

      expect(fake.sendCount, 1);

      // Le premier appelant annule : f1 échoue avec TileCancelledException,
      // mais la requête HTTP ne doit PAS être interrompue car f2 attend encore.
      cancel1.complete();
      await expectLater(f1, throwsA(isA<TileCancelledException>()));
      expect(fake.abortedUrls, isEmpty);

      fake.completeUrl(url, <int>[1, 2, 3, 4]);
      final bytes = await f2;
      expect(bytes, Uint8List.fromList(<int>[1, 2, 3, 4]));
    });

    test('interrompt réellement la requête quand tous les appelants annulent',
        () async {
      final fake = _FakeTileHttpClient();
      final client = HttpTileClient(client: fake);
      const url = 'https://data.geopf.fr/wmts?TILECOL=2&TILEROW=2';

      final cancel1 = Completer<void>();
      final f1 = client.fetchTileBytes(url, cancelLoading: cancel1.future);

      cancel1.complete();
      await expectLater(f1, throwsA(isA<TileCancelledException>()));
      await Future<void>.delayed(Duration.zero);
      expect(fake.abortedUrls, contains(url));
    });

    test('priorise les requêtes interactives sur l’arrière-plan et respecte FIFO',
        () async {
      final fake = _FakeTileHttpClient();
      final client = HttpTileClient(client: fake);

      // Sature les 12 slots interactifs pour mettre les suivantes en file d'attente.
      final activeUrls = List<String>.generate(
        12,
        (i) => 'https://data.geopf.fr/wmts?i=$i',
      );
      final activeFutures = <Future<Uint8List>>[
        for (final u in activeUrls) client.fetchTileBytes(u),
      ];
      expect(fake.startedUrls.length, 12);

      const bgUrl = 'https://data.geopf.fr/wmts?bg=1';
      const firstInteractive = 'https://data.geopf.fr/wmts?next=1';
      const secondInteractive = 'https://data.geopf.fr/wmts?next=2';

      final bgFuture = client.fetchTileBytes(
        bgUrl,
        priority: TileRequestPriority.background,
      );
      final i1Future = client.fetchTileBytes(
        firstInteractive,
        priority: TileRequestPriority.interactive,
      );
      final i2Future = client.fetchTileBytes(
        secondInteractive,
        priority: TileRequestPriority.interactive,
      );

      // Libère 3 slots : les 2 interactives doivent passer AVANT bgUrl, en ordre FIFO.
      fake.completeUrl(activeUrls[0], <int>[0]);
      fake.completeUrl(activeUrls[1], <int>[1]);
      fake.completeUrl(activeUrls[2], <int>[2]);
      await Future<void>.delayed(Duration.zero);

      expect(
        fake.startedUrls.sublist(12),
        <String>[firstInteractive, secondInteractive, bgUrl],
      );

      for (var i = 3; i < activeUrls.length; i++) {
        fake.completeUrl(activeUrls[i], <int>[i]);
      }
      fake.completeUrl(firstInteractive, <int>[10]);
      fake.completeUrl(secondInteractive, <int>[20]);
      fake.completeUrl(bgUrl, <int>[30]);

      await Future.wait<Uint8List>(<Future<Uint8List>>[
        ...activeFutures,
        bgFuture,
        i1Future,
        i2Future,
      ]);
    });
  });
}
