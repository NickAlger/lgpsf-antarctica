// count_support.cpp -- per-row window and deployed-support sizes of an LGPSF fit dump (2026-11-01, T5 diagnostic).
// Input (little-endian doubles): n; then n rows of [x y | wc_x wc_y W00 W01 W10 W11 | has_model mu_x mu_y S00 S01 S10 S11]
// (W = the window covariance, membership (x-wc)^T W^-1 (x-wc) <= 1; S = L L^T, membership at scale tau_a), then tau_a.
// Output: n int32 |W_rho|, then n int32 |D_rho| (D = W intersect {|L^-1 (x - mu)| <= tau_a}; 0 for a row without a model).
// The same exact point-in-ellipsoid test as production (ellipsoid_tree), one row at a time: memory O(n + one window).
#include <ellipsoid_tree/object_tree.hpp>
#include <algorithm>
#include <cstdio>
#include <vector>
using namespace ellipsoid_tree;
int main(int argc, char** argv) {
  if (argc != 3) { std::fprintf(stderr, "usage: count_support in.bin out.bin\n"); return 1; }
  FILE* f = std::fopen(argv[1], "rb"); double nd; if (std::fread(&nd, 8, 1, f) != 1) return 1;
  const long n = (long) nd; const int P = 15; std::vector<double> a((size_t) n * P);
  if ((long) std::fread(a.data(), 8, a.size(), f) != (long) a.size()) return 1;
  double tau_a; if (std::fread(&tau_a, 8, 1, f) != 1) return 1; std::fclose(f);
  std::vector<Ball> pts((size_t) n);
  for (long i = 0; i < n; ++i) { Eigen::VectorXd c(2); c << a[i * P], a[i * P + 1]; pts[(size_t) i] = Ball{c, 0.0}; }
  BallTree tree(pts);
  std::vector<int> nw((size_t) n, 0), nd_((size_t) n, 0);
  #pragma omp parallel for schedule(dynamic, 256)
  for (long i = 0; i < n; ++i) {
    const double* r = &a[(size_t) i * P];
    Ellipsoid w; w.mu = Eigen::Vector2d(r[2], r[3]); w.Sigma = (Eigen::Matrix2d() << r[4], r[5], r[6], r[7]).finished();
    std::vector<int> W = tree.collisions(w, 1.0); nw[(size_t) i] = (int) W.size();
    if (r[8] != 0.0) {
      Ellipsoid e; e.mu = Eigen::Vector2d(r[9], r[10]); e.Sigma = (Eigen::Matrix2d() << r[11], r[12], r[13], r[14]).finished();
      std::vector<int> F = tree.collisions(e, tau_a);
      std::sort(W.begin(), W.end()); std::sort(F.begin(), F.end()); std::vector<int> D;
      std::set_intersection(W.begin(), W.end(), F.begin(), F.end(), std::back_inserter(D)); nd_[(size_t) i] = (int) D.size();
    }
  }
  FILE* g = std::fopen(argv[2], "wb"); std::fwrite(nw.data(), 4, (size_t) n, g); std::fwrite(nd_.data(), 4, (size_t) n, g); std::fclose(g);
  return 0;
}
