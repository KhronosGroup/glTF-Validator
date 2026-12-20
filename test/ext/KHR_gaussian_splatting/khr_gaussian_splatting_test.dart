// Copyright 2026 Moholo Inc.
//
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:gltf/gltf.dart';
import 'package:test/test.dart';

import '../../utils.dart';

Future main() async {
  await compareReports('test/ext/KHR_gaussian_splatting');

  group('Evaluate valid objects', () {
    test('mesh.primitive.KHR_gaussian_splatting', () async {
      final gltf =
          (await read('ext/KHR_gaussian_splatting/data/primitive/valid.gltf'))
              .gltf;

      final primitive = gltf.meshes[0].primitives[0];
      final gaussianSplatting = primitive.extensions['KHR_gaussian_splatting']
          as KhrGaussianSplatting;
      expect(gaussianSplatting.kernel, 'ellipse');
      expect(gaussianSplatting.colorSpace, 'srgb_rec709_display');
      expect(gaussianSplatting.projection, 'perspective');
      expect(gaussianSplatting.sortingMethod, 'cameraDistance');
      expect(gaussianSplatting.extensions, isEmpty);

      expect(primitive.attributes.keys, [
        'POSITION',
        'KHR_gaussian_splatting:ROTATION',
        'KHR_gaussian_splatting:SCALE',
        'KHR_gaussian_splatting:OPACITY',
        'KHR_gaussian_splatting:SH_DEGREE_0_COEF_0'
      ]);
    });

    test('mesh.primitive.KHR_gaussian_splatting (quantized)', () async {
      final gltf = (await read(
              'ext/KHR_gaussian_splatting/data/primitive/valid_quantized.gltf'))
          .gltf;

      final gaussianSplatting = gltf.meshes[0].primitives[0]
          .extensions['KHR_gaussian_splatting'] as KhrGaussianSplatting;
      expect(gaussianSplatting.kernel, 'ellipse');
      expect(gaussianSplatting.colorSpace, 'lin_rec709_display');
      expect(gaussianSplatting.projection, 'perspective');
      expect(gaussianSplatting.sortingMethod, 'cameraDistance');
    });
  });
}
