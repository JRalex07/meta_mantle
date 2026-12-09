import 'package:flutter_test/flutter_test.dart';
import 'package:meta_mantle/meta_mantle_server.dart';

void main() {
  group('meta_mantle_core pure-Dart verification', () {
    test('renders HTML document and metadata without Flutter', () {
      const doc = HtmlDocument(
        metadata: WebMetadata(
          title: 'Pure Dart SSR',
          description: 'Zero Flutter SDK dependency at runtime or resolution.',
          canonical: 'https://example.com/pure-dart',
        ),
        bodyNodes: [
          ElementNode('h1', children: [TextNode('Hello Pure Dart')]),
        ],
      );
      final html = doc.render();
      expect(html, contains('<title>Pure Dart SSR</title>'));
      expect(html, contains('<h1>Hello Pure Dart</h1>'));
    });

    test('MetaMantleServerEngine serves routes in pure Dart VM', () async {
      final engine = MetaMantleServerEngine(
        routes: [
          MetaRoute<String>(
            pattern: '/hello',
            dataProvider: MemoryDataProvider<String>()..set('/hello', 'World'),
            metadataBuilder: (data, ctx) => WebMetadata(title: 'Hello $data'),
            htmlBuilder: (data, ctx) => [
              const MantleServerRenderer().render(
                MantleHeading(data)
                    .toNode(MantleNavigationContext(currentPath: '/hello')),
              ),
            ],
          ),
        ],
      );
      final res = await engine.handleRequest(
        ServerRequest(
          method: 'GET',
          uri: Uri.parse('https://example.com/hello'),
        ),
      );
      expect(res.statusCode, equals(200));
      expect(res.body, contains('<h1'));
      expect(res.body, contains('>World</h1>'));
    });
  });
}
