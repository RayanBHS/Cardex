import 'package:cardex/core/services/vehicle_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('electrifiee', () {
    test('vraies electriques et hybrides', () {
      expect(VehicleClassifier.isElectrified('Tesla', 'Model 3'), isTrue);
      expect(VehicleClassifier.isElectrified('Renault', 'Clio V E-Tech'), isTrue);
      expect(VehicleClassifier.isElectrified('Kia', 'EV6'), isTrue);
      expect(VehicleClassifier.isElectrified('Volkswagen', 'ID.3'), isTrue);
      expect(VehicleClassifier.isElectrified('Audi', 'Q4 e-tron'), isTrue);
      expect(VehicleClassifier.isElectrified('Peugeot', 'e-208'), isTrue);
      expect(VehicleClassifier.isElectrified('Toyota', 'Prius'), isTrue);
    });

    test('plus de faux positifs sur des fragments', () {
      expect(VehicleClassifier.isElectrified('Chevrolet', 'Camaro'), isFalse); // « ev »
      expect(VehicleClassifier.isElectrified('Caterham', 'Seven'), isFalse); // « ev »
      expect(VehicleClassifier.isElectrified('Jaguar', 'E-Pace'), isFalse);
      expect(VehicleClassifier.isElectrified('Mercedes', 'Classe E 220'), isFalse);
    });
  });

  group('tout-terrain', () {
    test('vrais tout-terrain', () {
      expect(VehicleClassifier.isOffroad('Jeep', 'Renegade'), isTrue);
      expect(VehicleClassifier.isOffroad('Toyota', 'Land Cruiser'), isTrue);
      expect(VehicleClassifier.isOffroad('Mercedes', 'G 63 AMG'), isTrue);
      expect(VehicleClassifier.isOffroad('Ford', 'Ranger Raptor'), isTrue);
    });

    test('plus de faux positifs', () {
      expect(VehicleClassifier.isOffroad('Volkswagen', 'Cross Polo'), isFalse); // « cross »
      expect(VehicleClassifier.isOffroad('Chrysler', 'PT Cruiser'), isFalse);
      expect(VehicleClassifier.isOffroad('Peugeot', '3008'), isFalse);
    });
  });

  group('sportive', () {
    test('vraies sportives', () {
      expect(VehicleClassifier.isSports('Volkswagen', 'Golf GTI'), isTrue);
      expect(VehicleClassifier.isSports('Audi', 'RS3'), isTrue);
      expect(VehicleClassifier.isSports('BMW', 'M4 Competition'), isTrue);
      expect(VehicleClassifier.isSports('Porsche', '911 GT3 RS'), isTrue);
      expect(VehicleClassifier.isSports('Mercedes', 'C 63 AMG'), isTrue);
      expect(VehicleClassifier.isSports('Ferrari', 'Roma'), isTrue);
      expect(VehicleClassifier.isSports('Renault', 'Clio RS'), isTrue);
    });

    test('plus de faux positifs', () {
      expect(VehicleClassifier.isSports('Opel', 'Corsa'), isFalse); // « rs »
      expect(VehicleClassifier.isSports('Kia', 'Sportage'), isFalse); // « sport »
      expect(VehicleClassifier.isSports('Audi', 'Q5 Sportback'), isFalse);
      expect(VehicleClassifier.isSports('Mercedes', 'Classe A AMG Line'), isFalse);
      expect(VehicleClassifier.isSports('BMW', 'Série 3 M Sport'), isFalse);
      expect(VehicleClassifier.isSports('Peugeot', 'Partner'), isFalse);
      expect(VehicleClassifier.isSports('Land Rover', 'Range Rover Sport'), isFalse);
    });
  });
}
