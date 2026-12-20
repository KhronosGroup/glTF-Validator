// Copyright 2026 Moholo Inc.
//
// SPDX-License-Identifier: Apache-2.0

library gltf.extensions.khr_gaussian_splatting;

import 'dart:math';

import 'package:gltf/src/base/gltf_property.dart';
import 'package:gltf/src/ext/extensions.dart';
import 'package:gltf/src/gl.dart' as gl;

const String KHR_GAUSSIAN_SPLATTING = 'KHR_gaussian_splatting';

const String KERNEL = 'kernel';
const String COLOR_SPACE = 'colorSpace';
const String PROJECTION = 'projection';
const String SORTING_METHOD = 'sortingMethod';

const List<String> KHR_GAUSSIAN_SPLATTING_MEMBERS = <String>[
  KERNEL,
  COLOR_SPACE,
  PROJECTION,
  SORTING_METHOD,
];

const String ELLIPSE = 'ellipse';
const String SRGB_REC709_DISPLAY = 'srgb_rec709_display';
const String LIN_REC709_DISPLAY = 'lin_rec709_display';
const String CAMERA_DISTANCE = 'cameraDistance';

// The extension allows other extensions to define additional values
// for these properties, so unknown values are reported with the default
// severity of VALUE_NOT_IN_LIST (Warning).
const List<String> KHR_GAUSSIAN_SPLATTING_KERNELS = <String>[ELLIPSE];

const List<String> KHR_GAUSSIAN_SPLATTING_COLOR_SPACES = <String>[
  SRGB_REC709_DISPLAY,
  LIN_REC709_DISPLAY,
];

const List<String> KHR_GAUSSIAN_SPLATTING_PROJECTIONS = <String>[PERSPECTIVE];

const List<String> KHR_GAUSSIAN_SPLATTING_SORTING_METHODS = <String>[
  CAMERA_DISTANCE
];

// Attribute semantics
const String KHR_GAUSSIAN_SPLATTING_ROTATION =
    '$KHR_GAUSSIAN_SPLATTING:ROTATION';
const String KHR_GAUSSIAN_SPLATTING_SCALE = '$KHR_GAUSSIAN_SPLATTING:SCALE';
const String KHR_GAUSSIAN_SPLATTING_OPACITY = '$KHR_GAUSSIAN_SPLATTING:OPACITY';

const int KHR_GAUSSIAN_SPLATTING_MAX_SH_DEGREE = 3;

String khrGaussianSplattingShSemantic(int degree, int coefficient) =>
    '$KHR_GAUSSIAN_SPLATTING:SH_DEGREE_${degree}_COEF_$coefficient';

const List<String> KHR_GAUSSIAN_SPLATTING_ELLIPSE_REQUIRED_ATTRIBUTES =
    <String>[
  POSITION,
  KHR_GAUSSIAN_SPLATTING_ROTATION,
  KHR_GAUSSIAN_SPLATTING_SCALE,
  KHR_GAUSSIAN_SPLATTING_OPACITY,
  '$KHR_GAUSSIAN_SPLATTING:SH_DEGREE_0_COEF_0',
];

class KhrGaussianSplatting extends GltfProperty {
  final String kernel;
  final String colorSpace;
  final String projection;
  final String sortingMethod;

  KhrGaussianSplatting._(this.kernel, this.colorSpace, this.projection,
      this.sortingMethod, Map<String, Object> extensions, Object extras)
      : super(extensions, extras);

  static KhrGaussianSplatting fromMap(
      Map<String, Object> map, Context context) {
    if (context.validate) {
      checkMembers(map, KHR_GAUSSIAN_SPLATTING_MEMBERS, context);
    }

    final kernel = getString(map, KERNEL, context,
        req: true, list: KHR_GAUSSIAN_SPLATTING_KERNELS);
    final colorSpace = getString(map, COLOR_SPACE, context,
        req: true, list: KHR_GAUSSIAN_SPLATTING_COLOR_SPACES);
    final projection = getString(map, PROJECTION, context,
        list: KHR_GAUSSIAN_SPLATTING_PROJECTIONS, def: PERSPECTIVE);
    final sortingMethod = getString(map, SORTING_METHOD, context,
        list: KHR_GAUSSIAN_SPLATTING_SORTING_METHODS, def: CAMERA_DISTANCE);

    final extensions = getExtensions(map, KhrGaussianSplatting, context);

    final gaussianSplatting = KhrGaussianSplatting._(kernel, colorSpace,
        projection, sortingMethod, extensions, getExtras(map, context));

    context.registerObjectsOwner(gaussianSplatting, extensions.values);

    return gaussianSplatting;
  }

  @override
  void link(Gltf gltf, Context context) {
    if (!context.validate || kernel != ELLIPSE) {
      return;
    }

    final owner = context.owners[this];
    if (owner is MeshPrimitive) {
      // The ellipse kernel rules apply to the mesh primitive itself,
      // so report them with the primitive's pointers.
      final extensionPath = context.path.toList(growable: false);
      if (extensionPath.length >= 2 &&
          extensionPath[extensionPath.length - 2] == EXTENSIONS) {
        context.path.length -= 2;
      }

      _checkEllipsePrimitive(owner, context);

      context.path
        ..clear()
        ..addAll(extensionPath);
    }
  }

  static void _checkEllipsePrimitive(MeshPrimitive primitive, Context context) {
    if (primitive.mode != -1 && primitive.mode != gl.POINTS) {
      context.addIssue(SemanticError.khrGaussianSplattingInvalidMode,
          args: [gl.MODES_NAMES[primitive.mode], ELLIPSE]);
    }

    final semantics = primitive.attributeSemantics.toSet();
    if (semantics.isNotEmpty) {
      context.path.add(ATTRIBUTES);

      for (final semantic
          in KHR_GAUSSIAN_SPLATTING_ELLIPSE_REQUIRED_ATTRIBUTES) {
        if (!semantics.contains(semantic)) {
          context.addIssue(SemanticError.khrGaussianSplattingMissingAttribute,
              args: [semantic, ELLIPSE]);
        }
      }

      // The highest degree with at least one coefficient defined.
      var usedDegree = 0;
      for (var degree = KHR_GAUSSIAN_SPLATTING_MAX_SH_DEGREE;
          degree > 0 && usedDegree == 0;
          degree--) {
        for (var coefficient = 0; coefficient <= 2 * degree; coefficient++) {
          if (semantics
              .contains(khrGaussianSplattingShSemantic(degree, coefficient))) {
            usedDegree = degree;
            break;
          }
        }
      }

      // All coefficients of the used degree and of all lower degrees
      // must be defined. Degree 0 is covered by the required attributes.
      for (var degree = 1; degree <= usedDegree; degree++) {
        for (var coefficient = 0; coefficient <= 2 * degree; coefficient++) {
          final semantic = khrGaussianSplattingShSemantic(degree, coefficient);
          if (!semantics.contains(semantic)) {
            context.addIssue(
                SemanticError.khrGaussianSplattingIncompleteSphericalHarmonics,
                args: [usedDegree, semantic]);
          }
        }
      }

      context.path.removeLast();
    }
  }
}

void _init(Context context) {
  void addFormats(String semantic, Iterable<AccessorFormat> formats) {
    context.attributeAccessorFormats
        .putIfAbsent(semantic, () => <AccessorFormat>{})
        .addAll(formats);
  }

  addFormats(KHR_GAUSSIAN_SPLATTING_ROTATION, const [
    AccessorFormat(VEC4, gl.FLOAT),
    AccessorFormat(VEC4, gl.BYTE, normalized: true),
    AccessorFormat(VEC4, gl.SHORT, normalized: true)
  ]);

  addFormats(KHR_GAUSSIAN_SPLATTING_SCALE, const [
    AccessorFormat(VEC3, gl.FLOAT),
    AccessorFormat(VEC3, gl.UNSIGNED_BYTE),
    AccessorFormat(VEC3, gl.UNSIGNED_BYTE, normalized: true),
    AccessorFormat(VEC3, gl.UNSIGNED_SHORT),
    AccessorFormat(VEC3, gl.UNSIGNED_SHORT, normalized: true)
  ]);

  addFormats(KHR_GAUSSIAN_SPLATTING_OPACITY, const [
    AccessorFormat(SCALAR, gl.FLOAT),
    AccessorFormat(SCALAR, gl.UNSIGNED_BYTE, normalized: true),
    AccessorFormat(SCALAR, gl.UNSIGNED_SHORT, normalized: true)
  ]);

  for (var degree = 0;
      degree <= KHR_GAUSSIAN_SPLATTING_MAX_SH_DEGREE;
      degree++) {
    for (var coefficient = 0; coefficient <= 2 * degree; coefficient++) {
      addFormats(khrGaussianSplattingShSemantic(degree, coefficient),
          const [AccessorFormat(VEC3, gl.FLOAT)]);
    }
  }

  // Data checks. Integer formats of scale and opacity cannot hold
  // invalid values, so only floating-point accessors are checked.
  context.attributeElementCheckers[KHR_GAUSSIAN_SPLATTING_ROTATION] =
      (accessor, path) => UnitQuaternionChecker(
          path, accessor.isFloat ? null : accessor.normalizeValue);

  context.attributeElementCheckers[KHR_GAUSSIAN_SPLATTING_SCALE] =
      (accessor, path) =>
          accessor.isFloat ? NonNegativeScaleChecker(path) : null;

  context.attributeElementCheckers[KHR_GAUSSIAN_SPLATTING_OPACITY] =
      (accessor, path) =>
          accessor.isFloat ? ClampedRangeFloatChecker(path) : null;
}

class UnitQuaternionChecker extends ElementChecker<num> {
  UnitQuaternionChecker(this.path, this.normalizeValue);

  double _sum = 0;

  @override
  final String path;

  final double Function(num value) normalizeValue;

  @override
  bool check(Context context, int index, int componentIndex, num value) {
    assert(componentIndex < 4);
    final v = normalizeValue != null ? normalizeValue(value) : value;
    _sum += v * v;
    if (3 == componentIndex) {
      if ((sqrt(_sum) - 1.0).abs() > unitLengthThresholdVec4) {
        context.addIssue(DataError.khrGaussianSplattingRotationNonUnit,
            name: path, args: [index - 3, index, sqrt(_sum)]);
      }
      _sum = 0;
    }

    return true;
  }
}

class NonNegativeScaleChecker extends ElementChecker<double> {
  const NonNegativeScaleChecker(this.path);

  @override
  final String path;

  @override
  bool check(Context context, int index, int componentIndex, double value) {
    if (value < 0.0) {
      context.addIssue(DataError.khrGaussianSplattingScaleNegative,
          name: path, args: [index, componentIndex, value]);
    }

    return true;
  }
}

const Extension khrGaussianSplattingExtension = Extension(
    KHR_GAUSSIAN_SPLATTING,
    <Type, ExtensionDescriptor>{
      MeshPrimitive: ExtensionDescriptor(KhrGaussianSplatting.fromMap)
    },
    init: _init);
