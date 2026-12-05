// Copyright 2024 The Khronos Group Inc.
//
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:gltf/gltf.dart';
import 'package:test/test.dart';

import '../../utils.dart';

Future main() async {
  await compareReports('test/ext/KHR_animation_pointer');

  group('Evaluate valid objects', () {
    test('animation.channel.target.KHR_animation_pointer', () async {
      final gltf = (await read(
              'ext/KHR_animation_pointer/data/animation/channel/target/valid.gltf',
              ignoreUnused: true,
              ignoreIncomplete: true))
          .gltf;

      final target0 = gltf.animations[0].channels[0].target;
      expect(target0.node, isNull);
      expect(target0.path, 'pointer');
      final pointer0 =
          target0.extensions['KHR_animation_pointer'] as KhrAnimationPointer;
      expect(pointer0.pointer,
          '/materials/0/pbrMetallicRoughness/baseColorFactor');
      expect(pointer0.extensions, isEmpty);

      final target1 = gltf.animations[0].channels[1].target;
      expect(target1.node, isNull);
      expect(target1.path, 'pointer');
      final pointer1 =
          target1.extensions['KHR_animation_pointer'] as KhrAnimationPointer;
      expect(pointer1.pointer,
          '/materials/0/pbrMetallicRoughness/roughnessFactor');
      expect(pointer1.extensions, isEmpty);
    });
  });

  group('Default PBR factors', () {
    for (final material in const <String, Map<String, Object>>{
      'omitted pbrMetallicRoughness': {},
      'empty pbrMetallicRoughness': {'pbrMetallicRoughness': <String, Object>{}}
    }.entries) {
      group(material.key, () {
        for (final factor in const <String, String>{
          'baseColorFactor': 'VEC4',
          'metallicFactor': 'SCALAR',
          'roughnessFactor': 'SCALAR'
        }.entries) {
          final pointer = '/materials/0/pbrMetallicRoughness/${factor.key}';
          test('${factor.key} accepts ${factor.value}', () {
            _expectPointerIssues(pointer, factor.value, [],
                material: material.value);
          });
          test('${factor.key} rejects an incompatible output type', () {
            _expectPointerIssues(
                pointer, 'VEC3', ['KHR_ANIMATION_POINTER_VECTOR_SIZE_MISMATCH'],
                material: material.value);
          });
        }
      });
    }
  });

  group('Undefined material properties', () {
    const pbr = '/materials/0/pbrMetallicRoughness';
    for (final pointer in const [
      pbr,
      '$pbr/baseColorFactor/0',
      '$pbr/metallicFactor/extra',
      '$pbr/roughnessFactor/extra',
      '$pbr/baseColorTexture/extensions/KHR_texture_transform/rotation',
      '$pbr/metallicRoughnessTexture/extensions/KHR_texture_transform/rotation',
      '$pbr/extensions/UNKNOWN_extension/factor',
      '$pbr/extras/factor',
      '/materials/0/extensions/KHR_materials_sheen/sheenRoughnessFactor',
      '/materials/1/pbrMetallicRoughness/metallicFactor'
    ]) {
      test(pointer, () {
        _expectPointerIssues(
            pointer, 'SCALAR', ['KHR_ANIMATION_POINTER_INVALID_POINTER']);
      });
    }
  });

  group('Perspective zfar', () {
    test('omitted zfar is undefined', () {
      _expectPointerIssues('/cameras/0/perspective/zfar', 'SCALAR',
          ['KHR_ANIMATION_POINTER_INVALID_POINTER'],
          perspective: {'yfov': 1.0, 'znear': 0.1});
    });
    test('explicit zfar is defined', () {
      _expectPointerIssues('/cameras/0/perspective/zfar', 'SCALAR', [],
          perspective: {'yfov': 1.0, 'znear': 0.1, 'zfar': 100.0});
    });
  });
}

void _expectPointerIssues(
    String pointer, String outputType, List<String> expectedIssues,
    {Map<String, Object> material = const <String, Object>{},
    Map<String, Object> perspective}) {
  final context =
      Context(options: ValidationOptions(ignoredIssues: ['UNUSED_OBJECT']));
  Gltf.fromMap({
    'asset': {'version': '2.0'},
    'extensionsUsed': ['KHR_animation_pointer'],
    'materials': [material],
    if (perspective != null)
      'cameras': [
        {'type': 'perspective', 'perspective': perspective}
      ],
    'accessors': [
      {
        'count': 2,
        'type': 'SCALAR',
        'componentType': 5126,
        'min': [0],
        'max': [1]
      },
      {'count': 2, 'type': outputType, 'componentType': 5126}
    ],
    'animations': [
      {
        'channels': [
          {
            'sampler': 0,
            'target': {
              'path': 'pointer',
              'extensions': {
                'KHR_animation_pointer': {'pointer': pointer}
              }
            }
          }
        ],
        'samplers': [
          {'input': 0, 'output': 1}
        ]
      }
    ]
  }, context);
  expect(context.issues.map((issue) => issue.type.code), expectedIssues);
}
