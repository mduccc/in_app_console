import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_device_info_ext/iac_device_info_ext.dart';
import 'package:iac_device_info_ext/src/iac_device_info_model.dart';

void main() {
  group('GIVEN an IacDeviceInfoModel', () {
    test('WHEN converting to JSON THEN all fields are included', () {
      // Arrange
      const model = IacDeviceInfoModel(
        platform: 'Android',
        osVersion: '14',
        model: 'Pixel 8',
        manufacturer: 'Google',
        architecture: 'arm64-v8a',
        totalRam: '8.0 GB',
        additionalInfo: 'shiba',
      );

      // Act
      final json = model.toJson();

      // Assert
      expect(json, {
        'platform': 'Android',
        'os_version': '14',
        'model': 'Pixel 8',
        'manufacturer': 'Google',
        'architecture': 'arm64-v8a',
        'total_ram': '8.0 GB',
        'additional_info': 'shiba',
      });
    });

    test(
        'WHEN manufacturer is empty and additionalInfo is null THEN they are omitted',
        () {
      // Arrange
      const model = IacDeviceInfoModel(
        platform: 'iOS',
        osVersion: '18.0',
        model: 'iPhone',
        manufacturer: '',
        architecture: 'iPhone16,1',
        totalRam: '6.0 GB',
      );

      // Act
      final json = model.toJson();

      // Assert
      expect(json.containsKey('manufacturer'), isFalse);
      expect(json.containsKey('additional_info'), isFalse);
    });
  });

  group('GIVEN IacDeviceInfoExtension.screenInfo', () {
    test(
        'WHEN given a physical size and pixel ratio THEN it returns the resolution and pixel ratio',
        () {
      // Act
      final info =
          IacDeviceInfoExtension.screenInfo(const Size(1179, 2556), 3.0);

      // Assert
      expect(info, {
        'screen_resolution': '1179 x 2556 px (393 x 852 logical)',
        'pixel_ratio': '3.00',
      });
    });
  });
}
