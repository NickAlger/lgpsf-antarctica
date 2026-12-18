/* pdsyevd_orth.c -- is pdsyevd's eigenvector matrix orthonormal?  A standalone, distributed reproducer for the defect seen
 * in oneMKL 2024.0 / 2025.1 ScaLAPACK on Stampede3 (2026-10-19): on a 1 x 1152 process grid (24 Skylake nodes, 48 ranks
 * each, block size 64) pdsyevd returned V with max |v_j^T v_j - 1| = 5.5e-2 at n = 32000 and 1.95e-2 at n = 48000 (random
 * vectors off by 13-23% under V V^T), while n = 4000 / 8000 / 16000 were orthonormal to 1e-14 -- the boundary at which
 * MKL's pdsyevd switches to its two-stage band reduction (n >= 650 sqrt(P)).  ELPA on the same matrix: 2.5e-13.
 *
 * The matrix (distributed from the start; every entry a pure function of (i, j, seed), so the same matrix for every P):
 *   mode A (default): T = W diag(lam) W^T with W = pdorgqr(pdgeqrf(G)) of a hash-generated Gaussian G, symmetrized
 *                     exactly by pdtran.  lam: 3% negative in [-415, 0), the rest decaying from 1.8e8 to 1 over the first
 *                     91% and below 1 after (the production spectrum's shape); the exact eigenvalues are known.
 *   mode B (GRADED=1): T = D + E, D = diag(lam by |lam| descending), E_ij = 0.3 sqrt(|D_ii D_jj|) g_ij / sqrt(n).
 * The solve: pdsyevd (jobz V, uplo L) with the workspace query plus the documented padding (as in the application), or
 * SOLVER=v pdsyev (the classic tridiagonalization path) or SOLVER=r pdsyevr.  The checks never gather V: G = V^T V by
 * pdgemm, scanned in place; R = T V - V diag(w) by pdgemm against a kept copy of T.  Memory: ~6 copies of the local
 * block (n^2 / P doubles each): 100 MB per rank at n = 48000 on 1152 ranks.
 *
 *   mpiexec -n P ./pdsyevd_orth n nb [seed]
 * env: GRID2D=1   near-square grid instead of 1 x P        SOLVER=v|r   pdsyev | pdsyevr instead of pdsyevd
 *      DENSE=f    move a fraction f of the positive eigenvalues into [1, 3] (a dense cluster, as in production)
 *      GRADED=1   mode B                                   LWPAD=0      LWORK / LIWORK exactly the query result
 *      WORKFILL=zero|rand|nan   initial contents of WORK / IWORK        RESID=0   skip the residual check
 *      PROBE=1    stop after the solve (no checks)         CLUSTERABS=f, CLUSTER=f   near-degenerate pairs (see the code)
 * Output: one RUN line (configuration, info, times, workspace), ORTH (|V^T V - I| maxima with the eigenvalues at the worst
 * columns), EIG (error against the exact spectrum, mode A), RESID, per-band BAND lines, and a grep-able SUMMARY line.
 * Build: tools/pdsyevd_orth/build.sh (MKL ScaLAPACK + BLACS over Intel MPI).  Job: submit.sh.
 */
#include <mpi.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

extern int  Csys2blacs_handle (MPI_Comm comm);
extern void Cblacs_pinfo (int *mypnum, int *nprocs);
extern void Cblacs_gridinit (int *ictxt, const char *layout, int nprow, int npcol);
extern void Cblacs_gridinfo (int ictxt, int *nprow, int *npcol, int *myrow, int *mycol);
extern void Cblacs_gridexit (int ictxt);
extern void descinit_ (int *desc, int *m, int *n, int *mb, int *nb, int *irsrc, int *icsrc, int *ictxt, int *lld, int *info);
extern int  numroc_ (int *n, int *nb, int *iproc, int *isrcproc, int *nprocs);
extern void pdsyevd_ (const char *jobz, const char *uplo, int *n, double *a, int *ia, int *ja, int *desca, double *w, double *z,
                      int *iz, int *jz, int *descz, double *work, int *lwork, int *iwork, int *liwork, int *info);
extern void pdsyev_ (const char *jobz, const char *uplo, int *n, double *a, int *ia, int *ja, int *desca, double *w, double *z,
                     int *iz, int *jz, int *descz, double *work, int *lwork, int *info);
#pragma weak mkl_get_version_string
extern void mkl_get_version_string (char *buf, int len);
extern void pdsyevr_ (const char *jobz, const char *range, const char *uplo, int *n, double *a, int *ia, int *ja, int *desca,
                      double *vl, double *vu, int *il, int *iu, int *m, int *nz, double *w, double *z, int *iz, int *jz,
                      int *descz, double *work, int *lwork, int *iwork, int *liwork, int *info);
extern void pdgeqrf_ (int *m, int *n, double *a, int *ia, int *ja, int *desca, double *tau, double *work, int *lwork, int *info);
extern void pdorgqr_ (int *m, int *n, int *k, double *a, int *ia, int *ja, int *desca, double *tau, double *work, int *lwork, int *info);
extern void pdgemm_ (const char *ta, const char *tb, int *m, int *n, int *k, double *alpha, double *a, int *ia, int *ja, int *desca,
                     double *b, int *ib, int *jb, int *descb, double *beta, double *c, int *ic, int *jc, int *descc);
extern void pdtran_ (int *m, int *n, double *alpha, double *a, int *ia, int *ja, int *desca, double *beta, double *c, int *ic,
                     int *jc, int *descc);

/* the original's spectrum RNG (xorshift, identical sequence) */
static unsigned long long rs;
static double urand (void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return (rs >> 11) * (1.0 / 9007199254740992.0); }
static int cmpd (const void *a, const void *b) { double x = *(const double *) a, y = *(const double *) b; return (x > y) - (x < y); }
static int cmpabsdesc (const void *a, const void *b) { double x = fabs (*(const double *) a), y = fabs (*(const double *) b); return (x < y) - (x > y); }

/* hash Gaussian: a pure function of (seed, i, j) */
static inline uint64_t mix64 (uint64_t z) { z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL; z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL; return z ^ (z >> 31); }
static double hgauss (uint64_t seed, uint32_t i, uint32_t j)
{
  uint64_t h1 = mix64 ((((uint64_t) i << 32) | j) + 0x9E3779B97F4A7C15ULL * (seed + 1));
  uint64_t h2 = mix64 (h1 + 0x9E3779B97F4A7C15ULL);
  double u = ((double) (h1 >> 11) + 1.) * (1. / 9007199254740993.);   /* (0, 1] */
  double v = (double) (h2 >> 11) * (1. / 9007199254740992.);           /* [0, 1) */
  return sqrt (-2. * log (u)) * cos (2. * M_PI * v);
}

static int nb_g, prow_g, pcol_g, myrow_g, mycol_g;
static inline int l2g_row (int i) { return (i / nb_g) * nb_g * prow_g + myrow_g * nb_g + i % nb_g; }
static inline int l2g_col (int j) { return (j / nb_g) * nb_g * pcol_g + mycol_g * nb_g + j % nb_g; }

/* |lam| bands for the per-column reports (by the computed w) */
#define NBAND 7
static const char *bandname[NBAND] = { "neg", "[0,1)", "[1,3]", "(3,10]", "(10,1e3]", "(1e3,1e6]", ">1e6" };
static int band_of (double x)
{
  if (x < 0) return 0;
  if (x < 1) return 1;
  if (x <= 3) return 2;
  if (x <= 10) return 3;
  if (x <= 1e3) return 4;
  if (x <= 1e6) return 5;
  return 6;
}

int
main (int argc, char **argv)
{
  int n, nb, rank, P, ictxt, prow = 1, pcol, myrow, mycol, tl_rows, tl_cols, lld, desc[9], info = 0;
  int izero = 0, ione = 1;
  double one = 1., zero = 0., half = 0.5;
  MPI_Init (&argc, &argv);
  MPI_Comm_rank (MPI_COMM_WORLD, &rank);
  MPI_Comm_size (MPI_COMM_WORLD, &P);
  n = argc > 1 ? atoi (argv[1]) : 2400;
  nb = argc > 2 ? atoi (argv[2]) : 64;
  long seed = argc > 3 ? atol (argv[3]) : 1;
  rs = 0x9E3779B97F4A7C15ULL ^ (unsigned long long) seed;
  for (int w = 0; w < 10; w++) urand ();

  const char *g2 = getenv ("GRID2D"), *sv = getenv ("SOLVER"), *gr = getenv ("GRADED"), *lp = getenv ("LWPAD"), *rsd = getenv ("RESID");
  const char *wf = getenv ("WORKFILL"), *df = getenv ("DENSE");
  const int grid2d = g2 && atoi (g2), use_r = sv && sv[0] == 'r', use_v = sv && sv[0] == 'v', graded = gr && atoi (gr), lwpad = lp ? atoi (lp) : 1;
  const int resid = rsd ? atoi (rsd) : 1;
  const double t_start = MPI_Wtime ();

  /* ---- spectrum: verbatim from the original ---- */
  double *lam = malloc (sizeof (double) * n);
  {
    const int nneg = (int) (0.03 * n), npos = n - nneg, kcut = (int) (0.91 * npos);
    const double pw = log (1.8e8) / log ((double) kcut);
    for (int k = 0; k < npos; k++) lam[k] = 1.8e8 * pow ((double) (k + 1), -pw);   /* 1.8e8 .. 1 at kcut .. below */
    for (int k = 0; k < nneg; k++) lam[npos + k] = -415.0 * pow ((double) (k + 1), -2.0) - 1e-3 * urand ();
    if (df) {
      const double f = atof (df); int nd = 0;
      /* deviation from the original: the 8 largest (k < 8) are never moved, so lam_max stays 1.8e8 for every n and seed
       * (the RNG draw still happens for every k, so the sequence is the original's) */
      for (int k = 0; k < npos; k++) if (urand () < f && k >= 8) { lam[k] = 1. + 2. * urand (); nd++; }
      if (rank == 0) printf ("DENSE %.2f: %d eigenvalues in [1, 3] (top 8 exempt)\n", f, nd);
    }
    const char *ca = getenv ("CLUSTERABS");
    if (ca) {
      const double f = atof (ca); int nca = 0, last = -1;
      for (int k = 0; k < n; k++) {
        if (fabs (lam[k]) >= 10.) continue;
        if (last >= 0 && urand () < f) { lam[k] = lam[last] + pow (10., -(5. + 5. * urand ())) * (urand () < 0.5 ? 1. : -1.); nca++; }
        last = k;
      }
      if (rank == 0) printf ("CLUSTERABS %.2f: %d eigenvalues placed within 1e-5..1e-10 of another\n", f, nca);
    }
    const char *cf = getenv ("CLUSTER");
    if (cf) {
      const double f = atof (cf); int ncl = 0;
      for (int k = 1; k < n; k++) if (urand () < f) {
        lam[k] = lam[k - 1] + 1.8e8 * pow (10., -(6. + 6. * urand ())) * (urand () < 0.5 ? 1. : -1.); ncl++; }
      if (rank == 0) printf ("CLUSTER %.2f: %d eigenvalues moved next to a neighbour\n", f, ncl);
    }
  }

  /* ---- grid and descriptor ---- */
  if (grid2d) for (int i = 1; (double) i * i <= (double) P; i++) if (P % i == 0) prow = i;
  pcol = P / prow;
  { int me_, np_; Cblacs_pinfo (&me_, &np_); }
  ictxt = Csys2blacs_handle (MPI_COMM_WORLD);
  Cblacs_gridinit (&ictxt, "R", prow, pcol);
  Cblacs_gridinfo (ictxt, &prow, &pcol, &myrow, &mycol);
  nb_g = nb; prow_g = prow; pcol_g = pcol; myrow_g = myrow; mycol_g = mycol;
  tl_rows = numroc_ (&n, &nb, &myrow, &izero, &prow);
  tl_cols = numroc_ (&n, &nb, &mycol, &izero, &pcol);
  lld = tl_rows > 1 ? tl_rows : 1;
  descinit_ (desc, &n, &n, &nb, &nb, &izero, &izero, &ictxt, &lld, &info);
  if (info) { if (rank == 0) printf ("descinit info %d\n", info); MPI_Abort (MPI_COMM_WORLD, 1); }
  const size_t nloc = (size_t) lld * (tl_cols > 1 ? tl_cols : 1);
  const int nblk = (n + nb - 1) / nb, idle_cols = pcol > nblk ? pcol - nblk : 0, idle_rows = prow > nblk ? prow - nblk : 0;
  const uint64_t seedW = (uint64_t) seed * 7919ULL + 17ULL;

  /* ---- T, distributed ---- */
  double *T = calloc (nloc, sizeof (double)), *Tkeep = resid ? calloc (nloc, sizeof (double)) : NULL;
  if (!graded) {
    double *A = calloc (nloc, sizeof (double)), *tau = malloc (sizeof (double) * (n + nb)), wq = 0., *work;
    int lw = -1;
    for (int lj = 0; lj < tl_cols; lj++) { int gj = l2g_col (lj);
      for (int i = 0; i < tl_rows; i++) A[i + (size_t) lj * lld] = hgauss (seedW, (uint32_t) l2g_row (i), (uint32_t) gj); }
    pdgeqrf_ (&n, &n, A, &ione, &ione, desc, tau, &wq, &lw, &info);
    lw = (int) wq + 64 * nb + 1024;
    { double wq2 = 0.; int lw2 = -1; pdorgqr_ (&n, &n, &n, A, &ione, &ione, desc, tau, &wq2, &lw2, &info); if ((int) wq2 + 64 * nb + 1024 > lw) lw = (int) wq2 + 64 * nb + 1024; }
    work = malloc (sizeof (double) * lw);
    pdgeqrf_ (&n, &n, A, &ione, &ione, desc, tau, work, &lw, &info);
    if (info && rank == 0) printf ("pdgeqrf info %d\n", info);
    pdorgqr_ (&n, &n, &n, A, &ione, &ione, desc, tau, work, &lw, &info);
    if (info && rank == 0) printf ("pdorgqr info %d\n", info);
    free (work); free (tau);
    double *WL = malloc (sizeof (double) * nloc);
    for (int lj = 0; lj < tl_cols; lj++) { double l = lam[l2g_col (lj)];
      for (int i = 0; i < tl_rows; i++) WL[i + (size_t) lj * lld] = A[i + (size_t) lj * lld] * l; }
    pdgemm_ ("N", "T", &n, &n, &n, &one, WL, &ione, &ione, desc, A, &ione, &ione, desc, &zero, T, &ione, &ione, desc);
    free (WL); free (A);
    double *S = Tkeep ? Tkeep : malloc (sizeof (double) * nloc);   /* exact symmetry: S = T/2 + T^T/2 */
    memcpy (S, T, sizeof (double) * nloc);
    pdtran_ (&n, &n, &half, T, &ione, &ione, desc, &half, S, &ione, &ione, desc);
    memcpy (T, S, sizeof (double) * nloc);
    if (!Tkeep) free (S);
  } else {
    double *lamD = malloc (sizeof (double) * n);
    memcpy (lamD, lam, sizeof (double) * n); qsort (lamD, n, sizeof (double), cmpabsdesc);
    const double sc = 0.3 / sqrt ((double) n);
    for (int lj = 0; lj < tl_cols; lj++) { int gj = l2g_col (lj);
      for (int i = 0; i < tl_rows; i++) { int gi = l2g_row (i);
        uint32_t a = gi < gj ? gi : gj, b = gi < gj ? gj : gi;
        double e = sc * sqrt (fabs (lamD[gi] * lamD[gj])) * hgauss (seedW, a, b);
        T[i + (size_t) lj * lld] = (gi == gj ? lamD[gi] : 0.) + e; } }
    if (Tkeep) memcpy (Tkeep, T, sizeof (double) * nloc);
    free (lamD);
  }
  MPI_Barrier (MPI_COMM_WORLD);
  const double t_built = MPI_Wtime ();

  /* ---- pdsyevd with the library's workspace query + padding (LWPAD=0: the bare query) ---- */
  double *V = calloc (nloc, sizeof (double)), *w = malloc (sizeof (double) * n);
  double t0, t1;
  long long lw_used = 0, liw_used = 0, lw_query = 0, liw_query = 0;
  {
    int lwork = -1, liwork = -1, iwkopt = 0; double wkopt = 0.;
    pdsyevd_ ("V", "L", &n, T, &ione, &ione, desc, w, V, &ione, &ione, desc, &wkopt, &lwork, &iwkopt, &liwork, &info);
    lwork = (int) wkopt; liwork = iwkopt; lw_query = lwork; liw_query = liwork;
    long long N = n, np = tl_rows, nq = tl_cols, NB = nb;
    long long a = 1 + 6 * N + 2 * np * nq, b = 3 * N + (NB * (np + 1) > 3 * NB ? NB * (np + 1) : 3 * NB);
    long long doc = (a > b ? a : b) + 2 * N;
    long long ormtr = (NB * (NB - 1) / 2 > (np + nq) * NB ? NB * (NB - 1) / 2 : (np + nq) * NB) + NB * NB;
    long long lasrt = N > np * (NB + nq) ? N : np * (NB + nq);
    long long lw2 = (long long) lwork + doc + ormtr + lasrt;
    long long liw = ((long long) liwork > 7 * N + 8 * (long long) pcol + 2 ? (long long) liwork : 7 * N + 8 * (long long) pcol + 2) + 2 * N;
    if (!lwpad) { lw2 = lwork; liw = liwork; }
    double *work = malloc (sizeof (double) * lw2); int *iwork = malloc (sizeof (int) * liw);
    lwork = (int) lw2; liwork = (int) liw; lw_used = lw2; liw_used = liw;
    if (wf && wf[0] == 'z') { memset (work, 0, sizeof (double) * lw2); memset (iwork, 0, sizeof (int) * liw); }
    if (wf && wf[0] == 'r') { for (long long q = 0; q < lw2; q++) work[q] = 1e3 * hgauss (seedW + 5, (uint32_t) (q & 0xffffffffu), (uint32_t) rank); for (long long q = 0; q < liw; q++) iwork[q] = (int) (urand () * 1000); }
    if (wf && wf[0] == 'n') { for (long long q = 0; q < lw2; q++) work[q] = NAN; for (long long q = 0; q < liw; q++) iwork[q] = -12345; }
    MPI_Barrier (MPI_COMM_WORLD);
    t0 = MPI_Wtime ();
    if (use_v) {   /* pdsyev: pdsytrd + QR iteration + pdormtr; its own query + the same padding */
      double q = 0.; int lwv = -1;
      pdsyev_ ("V", "L", &n, T, &ione, &ione, desc, w, V, &ione, &ione, desc, &q, &lwv, &info);
      long long lwv2 = (long long) q + doc + ormtr + lasrt; double *wv = malloc (sizeof (double) * lwv2); lwv = (int) lwv2;
      pdsyev_ ("V", "L", &n, T, &ione, &ione, desc, w, V, &ione, &ione, desc, wv, &lwv, &info);
      free (wv);
    } else if (!use_r) {
      pdsyevd_ ("V", "L", &n, T, &ione, &ione, desc, w, V, &ione, &ione, desc, work, &lwork, iwork, &liwork, &info);
    } else {
      double vl = 0., vu = 0., q; int il = 1, iu = n, m = 0, nz = 0, lwr = -1, liwr = -1, iq = 0;
      pdsyevr_ ("V", "A", "L", &n, T, &ione, &ione, desc, &vl, &vu, &il, &iu, &m, &nz, w, V, &ione, &ione, desc, &q, &lwr, &iq, &liwr, &info);
      lwr = (int) (2 * q) + 1000; liwr = 2 * iq + 1000;
      double *wr = malloc (sizeof (double) * lwr); int *iwr = malloc (sizeof (int) * liwr);
      pdsyevr_ ("V", "A", "L", &n, T, &ione, &ione, desc, &vl, &vu, &il, &iu, &m, &nz, w, V, &ione, &ione, desc, wr, &lwr, iwr, &liwr, &info);
      free (wr); free (iwr);
    }
    t1 = MPI_Wtime ();
    free (work); free (iwork);
  }
  { int infomax; MPI_Allreduce (&info, &infomax, 1, MPI_INT, MPI_MAX, MPI_COMM_WORLD); info = infomax; }
  if (rank == 0) {
    char vb[256] = "(not MKL)";
    if (mkl_get_version_string) mkl_get_version_string (vb, sizeof vb);
    printf ("LIB %s\n", vb);
  }
  if (rank == 0)
    printf ("RUN n %d nb %d P %d grid %d x %d %s mode %s dense %s lwpad %d workfill %s: %d blocks, idle process cols %d rows %d; "
            "info %d; build %.1f s, %s %.2f s; rank0 LWORK query %lld used %lld, LIWORK query %lld used %lld\n",
            n, nb, P, prow, pcol, use_v ? "pdsyev" : use_r ? "pdsyevr" : "pdsyevd", graded ? "GRADED" : "WLWt", df ? df : "-", lwpad, wf ? wf : "-",
            nblk, idle_cols, idle_rows, info, t_built - t_start, use_v ? "pdsyev" : use_r ? "pdsyevr" : "pdsyevd", t1 - t0, lw_query, lw_used, liw_query, liw_used);

  if (getenv ("PROBE") && atoi (getenv ("PROBE"))) {   /* PROBE=1: path detection only, no checks */
    if (rank == 0) printf ("PROBE: stopping after the solve (w range [%.4e, %.4e])\n", w[0], w[n - 1]);
    Cblacs_gridexit (ictxt); MPI_Finalize (); return 0;
  }
  /* ---- orthonormality, in place: G = V^T V into T's storage; per-column maxima as n-vectors ---- */
  pdgemm_ ("T", "N", &n, &n, &n, &one, V, &ione, &ione, desc, V, &ione, &ione, desc, &zero, T, &ione, &ione, desc);
  double *cold = calloc (n, sizeof (double)), *colo = calloc (n, sizeof (double)), *tmp = malloc (sizeof (double) * n);
  for (int lj = 0; lj < tl_cols; lj++) { int gj = l2g_col (lj); double o = 0., d = 0.;
    for (int i = 0; i < tl_rows; i++) { int gi = l2g_row (i); double e = fabs (T[i + (size_t) lj * lld] - (gi == gj ? 1. : 0.));
      if (gi == gj) d = e; else if (e > o) o = e; }
    cold[gj] = d; colo[gj] = o; }
  MPI_Allreduce (cold, tmp, n, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD); memcpy (cold, tmp, sizeof (double) * n);
  MPI_Allreduce (colo, tmp, n, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD); memcpy (colo, tmp, sizeof (double) * n);
  int jd = 0, jo = 0, nbad = 0;
  for (int j = 0; j < n; j++) { if (cold[j] > cold[jd]) jd = j; if (colo[j] > colo[jo]) jo = j; if (cold[j] > 1e-10) nbad++; }
  /* the row of the worst off-diagonal entry in column jo */
  struct { double v; int i; } loc = { -1., -1 }, gloc;
  for (int lj = 0; lj < tl_cols; lj++) if (l2g_col (lj) == jo)
    for (int i = 0; i < tl_rows; i++) { int gi = l2g_row (i); if (gi == jo) continue; double e = fabs (T[i + (size_t) lj * lld]); if (e > loc.v) { loc.v = e; loc.i = gi; } }
  MPI_Allreduce (&loc, &gloc, 1, MPI_DOUBLE_INT, MPI_MAXLOC, MPI_COMM_WORLD);
  #define ABSRANK(x) ({ int r_ = 0; for (int q = 0; q < n; q++) if (fabs (w[q]) > fabs (w[x])) r_++; r_; })
  double bdiag[NBAND] = { 0 }, boff[NBAND] = { 0 }, bres[NBAND] = { 0 }; int bcnt[NBAND] = { 0 };
  for (int j = 0; j < n; j++) { int b = band_of (w[j]); bcnt[b]++; if (cold[j] > bdiag[b]) bdiag[b] = cold[j]; if (colo[j] > boff[b]) boff[b] = colo[j]; }
  if (rank == 0) {
    printf ("ORTH |V^T V - I|: diag max %.3e (col %d, |lam| rank %d, lam %.4e); off max %.3e (row %d, col %d; lam_row %.4e, lam_col %.4e; "
            "|lam| ranks %d, %d); %d columns with |norm^2 - 1| > 1e-10\n",
            cold[jd], jd, ABSRANK (jd), w[jd], colo[jo], gloc.i, jo, gloc.i >= 0 ? w[gloc.i] : 0., w[jo], gloc.i >= 0 ? ABSRANK (gloc.i) : -1, ABSRANK (jo), nbad);
    /* the five worst columns by off-diagonal defect */
    printf ("ORTH worst columns (off, diag, col, lam, |lam| rank):");
    double *co = malloc (sizeof (double) * n); memcpy (co, colo, sizeof (double) * n);
    for (int t = 0; t < 5; t++) { int jm = 0; for (int j = 0; j < n; j++) if (co[j] > co[jm]) jm = j;
      printf ("  %.2e %.2e %d %.4e %d;", colo[jm], cold[jm], jm, w[jm], ABSRANK (jm)); co[jm] = -1.; }
    printf ("\n"); free (co);
  }
  /* ---- eigenvalue error vs the known spectrum (mode A only) ---- */
  if (rank == 0 && !graded) {
    double *ls = malloc (sizeof (double) * n); memcpy (ls, lam, sizeof (double) * n); qsort (ls, n, sizeof (double), cmpd);
    double lerr = 0., babs = 0., brel = 0.; int bn = 0, kerr = 0;
    for (int k = 0; k < n; k++) { double e = fabs (w[k] - ls[k]); if (e > lerr) { lerr = e; kerr = k; }
      if (ls[k] >= 1. && ls[k] <= 3.) { bn++; if (e > babs) babs = e; if (e / fabs (ls[k]) > brel) brel = e / fabs (ls[k]); } }
    printf ("EIG max |w - lam| %.3e = %.2e lam_max (at sorted index %d, lam %.4e); band [1,3] (%d values): max |dlam| %.3e, max rel %.3e; "
            "w range [%.4e, %.4e], lam range [%.4e, %.4e]\n", lerr, lerr / 1.8e8, kerr, ls[kerr], bn, babs, brel, w[0], w[n - 1], ls[0], ls[n - 1]);
    free (ls);
  } else if (rank == 0) {
    printf ("EIG (GRADED: exact spectrum unknown) w range [%.4e, %.4e]; count by band:", w[0], w[n - 1]);
    for (int b = 0; b < NBAND; b++) printf (" %s %d", bandname[b], bcnt[b]);
    printf ("\n");
  }
  /* ---- residual R = T V - V diag(w), column norms in place ---- */
  double *colr = NULL;
  if (Tkeep) {
    pdgemm_ ("N", "N", &n, &n, &n, &one, Tkeep, &ione, &ione, desc, V, &ione, &ione, desc, &zero, T, &ione, &ione, desc);
    colr = calloc (n, sizeof (double));
    for (int lj = 0; lj < tl_cols; lj++) { int gj = l2g_col (lj); double s = 0.;
      for (int i = 0; i < tl_rows; i++) { double r = T[i + (size_t) lj * lld] - w[gj] * V[i + (size_t) lj * lld]; s += r * r; }
      colr[gj] = s; }
    MPI_Allreduce (colr, tmp, n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
    int ja = 0, jr = 0; double rr = 0.;
    for (int j = 0; j < n; j++) { colr[j] = sqrt (tmp[j]); if (colr[j] > colr[ja]) ja = j; double q = colr[j] / (fabs (w[j]) > 1e-300 ? fabs (w[j]) : 1e-300); if (q > rr) { rr = q; jr = j; }
      int b = band_of (w[j]); if (colr[j] > bres[b]) bres[b] = colr[j]; }
    if (rank == 0)
      printf ("RESID max ||T v - w v|| %.3e (col %d, lam %.4e) = %.2e lam_max; max relative to |w_j| %.3e (col %d, lam %.4e, ||r|| %.3e)\n",
              colr[ja], ja, w[ja], colr[ja] / 1.8e8, rr, jr, w[jr], colr[jr]);
  }
  if (rank == 0) {
    printf ("BANDS (by w_j): band count max_diag max_off max_resid\n");
    for (int b = 0; b < NBAND; b++) printf ("BAND %-10s %6d %.2e %.2e %.2e\n", bandname[b], bcnt[b], bdiag[b], boff[b], Tkeep ? bres[b] : -1.);
    printf ("SUMMARY n %d P %d grid %dx%d nb %d %s%s%s info %d t_eig %.1f s | orth diag %.2e off %.2e bad_cols %d | resid %s | %s\n",
            n, P, prow, pcol, nb, use_v ? "pdsyev" : use_r ? "pdsyevr" : "pdsyevd", graded ? " GRADED" : "", df ? " DENSE" : "",
            info, t1 - t0, cold[jd], colo[jo], nbad, Tkeep ? "checked" : "skipped",
            (cold[jd] > 1e-10 || colo[jo] > 1e-10) ? "V NOT ORTHONORMAL" : "V orthonormal");
    printf ("DONE total %.1f s\n", MPI_Wtime () - t_start);
  }
  free (cold); free (colo); free (tmp); free (colr); free (T); free (Tkeep); free (V); free (w); free (lam);
  Cblacs_gridexit (ictxt);
  MPI_Finalize ();
  return 0;
}
