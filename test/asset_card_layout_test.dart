import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:_3dmarket/core/widgets/asset_card.dart';

void main() {
  testWidgets('AssetCard renders cleanly in carousel and explore grid', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              SizedBox(
                height: 340,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      AssetCard(
                        title: 'Cybernetic Arm',
                        price: 'Rp 75.000',
                        imageUrl: '',
                        rating: '4.9',
                        downloads: '120',
                        format: '.glb',
                        category: 'Karakter • GLB',
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: .58,
                ),
                itemCount: 2,
                itemBuilder: (_, i) => AssetCard(
                  title: 'Low Poly Mech $i',
                  price: 'GRATIS',
                  imageUrl: '',
                  rating: '4.8',
                  downloads: '54',
                  isFree: true,
                  format: '.glb',
                  category: 'Kendaraan • GLB',
                  expandWidth: true,
                  onTap: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Cybernetic Arm'), findsOneWidget);
    expect(find.text('Low Poly Mech 0'), findsOneWidget);
    expect(find.text('Low Poly Mech 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
