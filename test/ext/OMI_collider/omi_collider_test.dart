// Copyright 2026 The Khronos Group Inc.
//
// SPDX-License-Identifier: Apache-2.0

import 'package:gltf/gltf.dart';
import 'package:gltf/src/errors.dart';
import 'package:test/test.dart';

void main() {
  group('Primitive colliders', () {
    for (final type in ['box', 'sphere', 'capsule', 'cylinder']) {
      test('$type defaults and node reference', () {
        final context = _context();
        final gltf = _load({'type': type}, context);
        final root = gltf.extensions['OMI_collider'] as OmiColliderGltf;
        final collider = root.colliders[0];
        final node =
            gltf.nodes[0].extensions['OMI_collider'] as OmiColliderNode;
        expect(context.issues, isEmpty);
        expect(collider.type, type);
        expect(collider.isTrigger, isFalse);
        expect(collider.size, [1.0, 1.0, 1.0]);
        expect(collider.radius, 0.5);
        expect(collider.height, 2.0);
        expect(collider.mesh, -1);
        expect(node.collider, same(collider));
        expect(collider.isUsed, isTrue);
      });
    }

    test('name, extras, and explicit dimensions are preserved', () {
      final context = _context();
      final gltf = _load({
        'type': 'box',
        'name': 'Named box',
        'size': [2, 3, 4],
        'isTrigger': true,
        'extras': {'custom': 1}
      }, context);
      final collider =
          (gltf.extensions['OMI_collider'] as OmiColliderGltf).colliders[0];
      expect(context.issues, isEmpty);
      expect(collider.name, 'Named box');
      expect(collider.size, [2.0, 3.0, 4.0]);
      expect(collider.isTrigger, isTrue);
      expect(collider.extras, {'custom': 1});
    });

    test('capsule height must include both hemispheres', () {
      _expectIssues({'type': 'capsule', 'radius': 1, 'height': 1.5},
          ['OMI_COLLIDER_INVALID_CAPSULE_HEIGHT']);
    });
    test('capsule may have exactly twice its radius as its height', () {
      _expectIssues({'type': 'capsule', 'radius': 1, 'height': 2}, []);
    });
    test('cylinder height is independent of its radius', () {
      _expectIssues({'type': 'cylinder', 'radius': 1, 'height': 0.5}, []);
    });

    for (final property in <String, Object>{
      'size': [1, -1, 1],
      'radius': -1,
      'height': -1
    }.entries) {
      test('negative ${property.key}', () {
        final type = property.key == 'size' ? 'box' : 'capsule';
        _expectIssues({'type': type, property.key: property.value},
            ['VALUE_NOT_IN_RANGE']);
      });
    }
    test('wrong size length', () {
      _expectIssues({
        'type': 'box',
        'size': [1, 2]
      }, [
        'ARRAY_LENGTH_NOT_IN_LIST'
      ]);
    });
    test('wrong trigger type', () {
      _expectIssues({'type': 'box', 'isTrigger': 1}, ['TYPE_MISMATCH']);
    });
    test('missing collider type', () {
      _expectIssues({}, ['UNDEFINED_PROPERTY']);
    });
    test('unknown collider type', () {
      _expectIssues({'type': 'unknown'}, ['VALUE_NOT_IN_LIST']);
    });
    test('irrelevant properties are reported', () {
      _expectIssues({'type': 'box', 'radius': 1, 'height': 2},
          ['EXTRA_PROPERTY', 'EXTRA_PROPERTY']);
    });
  });

  group('Mesh colliders', () {
    for (final type in ['hull', 'trimesh']) {
      group(type, () {
        test('mesh is required', () {
          _expectIssues({'type': type}, ['UNDEFINED_PROPERTY']);
        });
        test('negative mesh index', () {
          _expectIssues({'type': type, 'mesh': -1}, ['INVALID_INDEX']);
        });
        test('noninteger mesh index', () {
          _expectIssues({'type': type, 'mesh': 0.5}, ['TYPE_MISMATCH']);
        });
        test('unresolved mesh is reported on the collider', () {
          final context = _context();
          _load({'type': type, 'mesh': 0}, context);
          expect(context.issues.map((issue) => issue.type.code),
              ['UNRESOLVED_REFERENCE']);
          expect(context.issues.single.pointer,
              '/extensions/OMI_collider/colliders/0/mesh');
        });
        test('unused colliders still validate mesh references', () {
          final context = _context();
          _load({'type': type, 'mesh': 0}, context, referenced: false);
          expect(context.issues.map((issue) => issue.type.code),
              ['UNRESOLVED_REFERENCE']);
        });
        for (final mode in [0, 1, 2, 3]) {
          test('nontriangle primitive mode $mode is rejected', () {
            final context = _context();
            _load({'type': type, 'mesh': 0}, context, meshes: [_mesh(mode)]);
            expect(context.issues.map((issue) => issue.type.code),
                ['OMI_COLLIDER_INVALID_MESH']);
          });
        }
        for (final mode in [4, 5, 6]) {
          test('triangle primitive mode $mode is accepted and used', () {
            final context = _context();
            final gltf = _load({'type': type, 'mesh': 0}, context,
                meshes: [_mesh(mode)]);
            expect(context.issues, isEmpty);
            expect(gltf.meshes[0].isUsed, isTrue);
          });
        }
      });
    }

    test('malformed mesh entry does not crash', () {
      final context = _context();
      _load({'type': 'trimesh', 'mesh': 0}, context, meshes: [null]);
      expect(context.issues.map((issue) => issue.type.code),
          ['TYPE_MISMATCH', 'UNRESOLVED_REFERENCE']);
    });
    test('shared colliders report a bad mesh once', () {
      final context = _context();
      _load({'type': 'trimesh', 'mesh': 0}, context, nodes: [_node(), _node()]);
      expect(context.issues.map((issue) => issue.type.code),
          ['UNRESOLVED_REFERENCE']);
    });
    test('irrelevant primitive mesh does not mark a mesh as used', () {
      final context = _context();
      final gltf =
          _load({'type': 'box', 'mesh': 0}, context, meshes: [_mesh(4)]);
      expect(
          context.issues.map((issue) => issue.type.code), ['EXTRA_PROPERTY']);
      expect(gltf.meshes[0].isUsed, isFalse);
    });
    test('trimesh trigger remains informational', () {
      final context = _context();
      _load({'type': 'trimesh', 'mesh': 0, 'isTrigger': true}, context,
          meshes: [_mesh(4)]);
      expect(context.issues.map((issue) => issue.type.code),
          ['OMI_COLLIDER_TRIMESH_TRIGGER']);
      expect(context.issues.single.severity, Severity.Information);
    });
  });

  group('Node references', () {
    test('references are linked when validation is disabled', () {
      final context = Context(validate: false);
      final gltf = _load({'type': 'box'}, context);
      final root = gltf.extensions['OMI_collider'] as OmiColliderGltf;
      final node = gltf.nodes[0].extensions['OMI_collider'] as OmiColliderNode;
      expect(node.collider, same(root.colliders[0]));
      expect(context.issues, isEmpty);
    });
    test('unresolved collider index', () {
      final context = _context();
      _load({'type': 'box'}, context, nodes: [_node(1)]);
      expect(context.issues.map((issue) => issue.type.code),
          ['UNRESOLVED_REFERENCE']);
      expect(context.issues.single.pointer,
          '/nodes/0/extensions/OMI_collider/collider');
    });
    test('missing collider index', () {
      final context = _context();
      _load({'type': 'box'}, context,
          nodes: [
            {
              'extensions': {'OMI_collider': <String, Object>{}}
            }
          ]);
      expect(context.issues.map((issue) => issue.type.code),
          ['UNDEFINED_PROPERTY']);
    });
    test('missing root extension', () {
      final context = _context();
      Gltf.fromMap({
        'asset': {'version': '2.0'},
        'extensionsUsed': ['OMI_collider'],
        'nodes': [_node()]
      }, context);
      expect(context.issues.map((issue) => issue.type.code),
          ['UNSATISFIED_DEPENDENCY']);
    });
    test('sharing a mesh node is a warning', () {
      final context = _context();
      _load({'type': 'box'}, context,
          meshes: [_mesh(4)], nodes: [_node()..['mesh'] = 0]);
      expect(
          context.issues.map((issue) => issue.type.code), ['SHARES_NODE_WITH']);
      expect(context.issues.single.severity, Severity.Warning);
    });
    test('sharing a camera node is a warning', () {
      final context = _context();
      _load({'type': 'box'}, context,
          nodes: [_node()..['camera'] = 0],
          cameras: [
            {
              'type': 'perspective',
              'perspective': {'yfov': 1, 'znear': 0.1}
            }
          ]);
      expect(
          context.issues.map((issue) => issue.type.code), ['SHARES_NODE_WITH']);
      expect(context.issues.single.severity, Severity.Warning);
    });
  });
}

Context _context() =>
    Context(options: ValidationOptions(ignoredIssues: ['UNUSED_OBJECT']));

void _expectIssues(Map<String, Object> collider, List<String> expected) {
  final context = _context();
  _load(collider, context);
  expect(context.issues.map((issue) => issue.type.code), expected);
}

Map<String, Object> _node([int collider = 0]) => {
      'extensions': {
        'OMI_collider': {'collider': collider}
      }
    };

Map<String, Object> _mesh(int mode) => {
      'primitives': [
        {
          'attributes': {'POSITION': 0},
          'mode': mode
        }
      ]
    };

Gltf _load(Map<String, Object> collider, Context context,
        {bool referenced = true,
        List<Object> meshes,
        List<Map<String, Object>> nodes,
        List<Map<String, Object>> cameras}) =>
    Gltf.fromMap({
      'asset': {'version': '2.0'},
      'extensionsUsed': ['OMI_collider'],
      'extensions': {
        'OMI_collider': {
          'colliders': [collider]
        }
      },
      if (referenced) 'nodes': nodes ?? [_node()],
      if (meshes != null) ...{
        'meshes': meshes,
        'accessors': [
          {
            'componentType': 5126,
            'count': 6,
            'type': 'VEC3',
            'min': [0, 0, 0],
            'max': [1, 1, 1]
          }
        ]
      },
      if (cameras != null) 'cameras': cameras
    }, context);
