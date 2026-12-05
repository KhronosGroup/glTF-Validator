// Copyright 2026 The Khronos Group Inc.
//
// SPDX-License-Identifier: Apache-2.0

import 'package:gltf/gltf.dart';
import 'package:gltf/src/errors.dart';
import 'package:test/test.dart';

void main() {
  group('Body properties', () {
    for (final type in [
      'static',
      'kinematic',
      'character',
      'rigid',
      'vehicle',
      'trigger'
    ]) {
      test('$type defaults', () {
        final context = _context();
        final gltf = _load({'type': type}, context);
        final body =
            gltf.nodes[0].extensions['OMI_physics_body'] as OmiPhysicsBody;
        expect(context.issues, isEmpty);
        expect(body.type, type);
        expect(body.mass, 1.0);
        expect(body.linearVelocity, [0.0, 0.0, 0.0]);
        expect(body.angularVelocity, [0.0, 0.0, 0.0]);
        expect(body.inertiaTensor, List<double>.filled(9, 0));
      });
    }

    test('explicit properties and extras are preserved', () {
      final context = _context();
      final gltf = _load({
        'type': 'rigid',
        'mass': 2.5,
        'linearVelocity': [1, -2, 3],
        'angularVelocity': [-1, 2, -3],
        'inertiaTensor': [2, -0.1, 0, -0.1, 3, 0, 0, 0, 4],
        'extras': {'custom': true}
      }, context);
      final body =
          gltf.nodes[0].extensions['OMI_physics_body'] as OmiPhysicsBody;
      expect(context.issues, isEmpty);
      expect(body.mass, 2.5);
      expect(body.linearVelocity, [1.0, -2.0, 3.0]);
      expect(body.angularVelocity, [-1.0, 2.0, -3.0]);
      expect(
          body.inertiaTensor, [2.0, -0.1, 0.0, -0.1, 3.0, 0.0, 0.0, 0.0, 4.0]);
      expect(body.extras, {'custom': true});
    });
    test('missing body type', () {
      _expectIssues({}, ['UNDEFINED_PROPERTY']);
    });
    test('unknown body type', () {
      _expectIssues({'type': 'unknown'}, ['VALUE_NOT_IN_LIST']);
    });
    test('wrong body type representation', () {
      _expectIssues({'type': 1}, ['TYPE_MISMATCH']);
    });
    test('wrong mass type', () {
      _expectIssues({'type': 'rigid', 'mass': 'heavy'}, ['TYPE_MISMATCH']);
    });
    test('zero mass', () {
      _expectIssues({'type': 'rigid', 'mass': 0}, []);
    });
    test('unknown body property', () {
      _expectIssues({'type': 'rigid', 'custom': true}, ['UNEXPECTED_PROPERTY']);
    });

    for (final property in ['linearVelocity', 'angularVelocity']) {
      group(property, () {
        test('wrong length', () {
          _expectIssues({
            'type': 'rigid',
            property: [0, 0]
          }, [
            'ARRAY_LENGTH_NOT_IN_LIST'
          ]);
        });
        test('wrong container type', () {
          _expectIssues({'type': 'rigid', property: 1}, ['TYPE_MISMATCH']);
        });
        test('nonnumeric component', () {
          _expectIssues({
            'type': 'rigid',
            property: [0, 'invalid', 0]
          }, [
            'ARRAY_TYPE_MISMATCH'
          ]);
        });
      });
    }
  });

  group('Inertia tensors', () {
    for (final length in [1, 8, 10]) {
      test('wrong length $length does not crash', () {
        _expectIssues(
            {'type': 'rigid', 'inertiaTensor': List<int>.filled(length, 0)},
            ['ARRAY_LENGTH_NOT_IN_LIST']);
      });
    }
    test('empty tensor does not crash', () {
      _expectIssues(
          {'type': 'rigid', 'inertiaTensor': <double>[]}, ['EMPTY_ENTITY']);
    });
    test('wrong container type does not crash', () {
      _expectIssues({'type': 'rigid', 'inertiaTensor': 1}, ['TYPE_MISMATCH']);
    });
    test('null tensor', () {
      _expectIssues(
          {'type': 'rigid', 'inertiaTensor': null}, ['TYPE_MISMATCH']);
    });
    test('nonnumeric tensor component does not crash', () {
      _expectIssues({
        'type': 'rigid',
        'inertiaTensor': [0, 0, 0, 0, 'invalid', 0, 0, 0, 0]
      }, [
        'ARRAY_TYPE_MISMATCH'
      ]);
    });
    for (final index in [1, 2, 5]) {
      test('asymmetric component $index', () {
        final tensor = List<int>.filled(9, 0)..[index] = 1;
        final context = _context();
        _load({'type': 'rigid', 'inertiaTensor': tensor}, context);
        expect(context.issues.map((issue) => issue.type.code),
            ['OMI_PHYSICS_BODY_INVALID_INERTIA_TENSOR']);
        expect(context.issues.single.pointer,
            '/nodes/0/extensions/OMI_physics_body/inertiaTensor');
      });
    }
    test('symmetry is validated while parsing the body', () {
      final context = _context();
      OmiPhysicsBody.fromMap({
        'type': 'rigid',
        'inertiaTensor': [0, 1, 0, 0, 0, 0, 0, 0, 0]
      }, context);
      expect(context.issues.map((issue) => issue.type.code),
          ['OMI_PHYSICS_BODY_INVALID_INERTIA_TENSOR']);
    });
  });

  group('Collider children', () {
    test('body without colliders is informational at the body pointer', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'}, children: null)
          ]);
      expect(context.issues.map((issue) => issue.type.code),
          ['OMI_PHYSICS_BODY_MISSING_COLLIDER']);
      expect(context.issues.single.severity, Severity.Information);
      expect(context.issues.single.pointer,
          '/nodes/0/extensions/OMI_physics_body');
    });
    test('noncollider child', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'}),
            {
              'extras': {'other': true}
            }
          ]);
      expect(context.issues.map((issue) => issue.type.code),
          ['OMI_PHYSICS_BODY_MISSING_COLLIDER']);
    });
    test('indirect collider is not associated with this legacy body format',
        () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'}),
            {
              'children': [2]
            },
            _colliderNode()
          ]);
      expect(context.issues.map((issue) => issue.type.code),
          ['OMI_PHYSICS_BODY_MISSING_COLLIDER']);
    });
    test('unresolved child before a valid collider does not crash', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'}, children: [99, 1]),
            _colliderNode()
          ]);
      expect(context.issues.map((issue) => issue.type.code),
          ['UNRESOLVED_REFERENCE']);
    });
    test('only unresolved children does not crash', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'}, children: [99])
          ]);
      expect(context.issues.map((issue) => issue.type.code),
          ['UNRESOLVED_REFERENCE', 'OMI_PHYSICS_BODY_MISSING_COLLIDER']);
    });
    test('collider may precede the body in the nodes array', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _colliderNode(),
            _bodyNode({'type': 'rigid'}, children: [0])
          ],
          properties: {
            'scenes': [
              {
                'nodes': [1]
              }
            ]
          });
      expect(context.issues, isEmpty);
    });
  });

  group('Node sharing', () {
    test('collider warning retains the child-node suggestion', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            {
              'children': [1],
              'extensions': {
                'OMI_physics_body': {'type': 'rigid'},
                'OMI_collider': {'collider': 0}
              }
            },
            _colliderNode()
          ]);
      expect(
          context.issues.map((issue) => issue.type.code), ['SHARES_NODE_WITH']);
      expect(context.issues.single.severity, Severity.Warning);
      expect(context.issues.single.message,
          contains('Move the collider to a child node.'));
    });
    test('mesh sharing remains a warning without the optional hint', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'})..['mesh'] = 0,
            _colliderNode()
          ],
          properties: {
            'meshes': [
              {
                'primitives': [
                  {
                    'attributes': {'POSITION': 0}
                  }
                ]
              }
            ],
            'accessors': [
              {
                'componentType': 5126,
                'type': 'VEC3',
                'count': 3,
                'min': [0, 0, 0],
                'max': [1, 1, 1]
              }
            ]
          });
      expect(
          context.issues.map((issue) => issue.type.code), ['SHARES_NODE_WITH']);
      expect(context.issues.single.severity, Severity.Warning);
      expect(context.issues.single.message, isNot(contains('Move the')));
    });
    test('camera sharing remains a warning', () {
      final context = _context();
      _load({'type': 'rigid'}, context,
          nodes: [
            _bodyNode({'type': 'rigid'})..['camera'] = 0,
            _colliderNode()
          ],
          properties: {
            'cameras': [
              {
                'type': 'perspective',
                'perspective': {'yfov': 1, 'znear': 0.1}
              }
            ]
          });
      expect(
          context.issues.map((issue) => issue.type.code), ['SHARES_NODE_WITH']);
      expect(context.issues.single.severity, Severity.Warning);
    });
  });

  test('validation may be disabled', () {
    final context = Context(validate: false);
    final gltf = _load({'type': 'rigid'}, context);
    expect(gltf.nodes[0].extensions['OMI_physics_body'], isA<OmiPhysicsBody>());
    expect(context.issues, isEmpty);
  });
}

Context _context() =>
    Context(options: ValidationOptions(ignoredIssues: ['UNUSED_OBJECT']));

void _expectIssues(Map<String, Object> body, List<String> expected) {
  final context = _context();
  _load(body, context);
  expect(context.issues.map((issue) => issue.type.code), expected);
}

Map<String, Object> _bodyNode(Map<String, Object> body,
        {List<int> children = const [1]}) =>
    {
      'extensions': {'OMI_physics_body': body},
      if (children != null) 'children': children.toList(growable: false)
    };

Map<String, Object> _colliderNode() => {
      'extensions': {
        'OMI_collider': {'collider': 0}
      }
    };

Gltf _load(Map<String, Object> body, Context context,
        {List<Map<String, Object>> nodes,
        Map<String, Object> properties = const <String, Object>{}}) =>
    Gltf.fromMap({
      'asset': {'version': '2.0'},
      'extensionsUsed': ['OMI_physics_body', 'OMI_collider'],
      'extensions': {
        'OMI_collider': {
          'colliders': [
            {'type': 'box'}
          ]
        }
      },
      'nodes': nodes ?? [_bodyNode(body), _colliderNode()],
      'scene': 0,
      'scenes': [
        {
          'nodes': [0]
        }
      ],
      ...properties
    }, context);
