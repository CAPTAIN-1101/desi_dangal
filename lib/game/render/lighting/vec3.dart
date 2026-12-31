import "dart:math" as math;

/// Small 3D vector for lighting maths.
///
/// Axes: x right, y **up**, z toward the viewer. (Screen y points down, so
/// convert with `-dy` when going between the two.)
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final double l = length;
    if (l < 1e-9) return const Vec3(0, 0, 1);
    return Vec3(x / l, y / l, z / l);
  }

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);

  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  @override
  String toString() => "Vec3($x, $y, $z)";
}
