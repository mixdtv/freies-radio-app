import 'package:flutter_test/flutter_test.dart';
import 'package:radiozeit/features/location/model/location.dart';

void main() {
  test('coarse location hides the exact position but stays nearby', () {
    final exact = Location(latitude: 52.5200066, longitude: 13.404954);
    expect(exact.coarse.toString(), '52.52|13.4');
    expect(exact.calculateDistance(exact.coarse), lessThan(0.7));
  });

  test('coarse location handles negative coordinates', () {
    final exact = Location(latitude: -33.8688, longitude: -70.6693);
    expect(exact.coarse.toString(), '-33.87|-70.67');
  });
}
