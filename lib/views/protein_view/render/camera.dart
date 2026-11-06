import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';

class OrbitCamera {
  Vector3 target;
  double distance;
  double yaw;   // Rotation around Y axis (radians)
  double pitch; // Rotation around X axis (radians)
  Offset pan;   // Screen pan offset

  OrbitCamera({
    Vector3? target,
    this.distance = 40.0,
    this.yaw = 0.5,
    this.pitch = 0.3,
    this.pan = Offset.zero,
  }) : target = target ?? Vector3.zero();

  void rotate(double deltaX, double deltaY) {
    yaw += deltaX * 0.01;
    pitch += deltaY * 0.01;
    // Limit pitch to prevent gimbal flipping
    pitch = pitch.clamp(-math.pi / 2 + 0.05, math.pi / 2 - 0.05);
  }

  void zoom(double factor) {
    distance = (distance / factor).clamp(5.0, 500.0);
  }

  void addPan(Offset delta) {
    pan += delta;
  }

  void reset(Vector3 newTarget, double boundingRadius) {
    target = newTarget;
    distance = math.max(15.0, boundingRadius * 2.8);
    yaw = 0.5;
    pitch = 0.3;
    pan = Offset.zero;
  }
}
