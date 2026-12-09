import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/services/pending_interactions.dart';

void main() {
  final store = PendingInteractions.instance;
  setUp(store.clear);

  test('keeps permission and question requests, once each', () {
    store.add('permission', 'r1', {'toolName': 'Bash'});
    store.add('permission', 'r1', {'toolName': 'Bash'});
    store.add('question', 'q1', {});
    expect(store.items.map((i) => i.requestId), ['r1', 'q1']);
  });

  test('ignores other interaction kinds and empty ids', () {
    store.add('form', 'f1', {});
    store.add('plan', 'p1', {});
    store.add('permission', '', {});
    expect(store.items, isEmpty);
  });

  test('resolve removes the request and notifies', () {
    var notified = 0;
    void listener() => notified++;
    store.add('permission', 'r1', {});
    store.addListener(listener);
    store.resolve('r1');
    store.resolve('missing');
    store.removeListener(listener);
    expect(store.items, isEmpty);
    expect(notified, 1);
  });

  test('knows which session a request waits on', () {
    store.add('question', 'q2', {}, chatJid: 'app:c:user:a');
    store.add('permission', 'r2', {});
    expect(store.waitsOn('app:c:user:a'), isTrue);
    expect(store.waitsOn('app:c:user:b'), isFalse);
    store.resolve('q2');
    expect(store.waitsOn('app:c:user:a'), isFalse);
  });
}
